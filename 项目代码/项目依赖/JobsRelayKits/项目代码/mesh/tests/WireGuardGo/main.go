// Independent WireGuard endpoint. Both the virtual network and private key live in memory.
package main

import (
	"crypto/ecdh"
	"crypto/rand"
	"encoding/base64"
	"fmt"
	"net"
	"net/netip"
	"os"
	"time"

	"golang.zx2c4.com/wireguard/conn"
	"golang.zx2c4.com/wireguard/device"
	"golang.zx2c4.com/wireguard/tun/netstack"
)

// Only loopback is permitted, even for the ephemeral listener.
type localBind struct {
	conn.Bind
	udp *net.UDPConn
}

func (l *localBind) BatchSize() int       { return 1 }
func (l *localBind) SetMark(uint32) error { return nil }
func (l *localBind) Close() error {
	if l.udp == nil {
		return nil
	}
	err := l.udp.Close()
	l.udp = nil
	return err
}

func (l *localBind) Open(port uint16) ([]conn.ReceiveFunc, uint16, error) {
	s, e := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1), Port: int(port)})
	if e != nil {
		return nil, 0, e
	}
	l.udp = s
	receive := func(data [][]byte, size []int, peers []conn.Endpoint) (int, error) {
		n, sender, err := s.ReadFromUDPAddrPort(data[0])
		if err != nil {
			return 0, err
		}
		size[0] = n
		peers[0], err = l.ParseEndpoint(sender.String())
		if err != nil {
			return 0, err
		}
		return 1, nil
	}
	return []conn.ReceiveFunc{receive}, uint16(s.LocalAddr().(*net.UDPAddr).Port), nil
}

func (l *localBind) Send(bufs [][]byte, ep conn.Endpoint) error {
	addr, err := netip.ParseAddrPort(ep.DstToString())
	if err != nil || !addr.Addr().IsLoopback() {
		return fmt.Errorf("non-loopback endpoint")
	}
	for _, b := range bufs {
		if _, e := l.udp.WriteToUDPAddrPort(b, addr); e != nil {
			return e
		}
	}
	return nil
}

func run() error {
	client, e := ecdh.X25519().GenerateKey(rand.Reader)
	if e != nil {
		return e
	}
	fmt.Println(base64.StdEncoding.EncodeToString(client.PublicKey().Bytes()))
	var ip, server, serverAddr, key string
	if _, e := fmt.Fscan(os.Stdin, &ip, &server, &serverAddr, &key); e != nil {
		return e
	}
	public, e := base64.StdEncoding.DecodeString(key)
	if e != nil {
		return e
	}
	peer, e := netip.ParseAddrPort(server)
	if e != nil {
		return e
	}
	dev, stack, e := netstack.CreateNetTUN([]netip.Addr{netip.MustParseAddr(ip)}, nil, 1280)
	if e != nil {
		return e
	}
	wg := device.NewDevice(dev, &localBind{Bind: conn.NewStdNetBind()}, device.NewLogger(device.LogLevelSilent, ""))
	defer wg.Close()
	conf := fmt.Sprintf("private_key=%x\npublic_key=%x\nendpoint=%s\nallowed_ip=%s/32\n", client.Bytes(), public, serverAddr, peer.Addr())
	if wg.IpcSet(conf) != nil {
		return fmt.Errorf("peer config rejected")
	}
	if e = wg.Up(); e != nil {
		return e
	}
	socket, e := stack.DialUDPAddrPort(netip.AddrPort{}, peer)
	if e != nil {
		return e
	}
	defer socket.Close()
	if e = socket.SetDeadline(time.Now().Add(5 * time.Second)); e != nil {
		return e
	}
	msg := "JobsRelayKits-interop"
	if _, e = socket.Write([]byte(msg)); e != nil {
		return e
	}
	var packet [1500]byte
	n, e := socket.Read(packet[:])
	if e != nil {
		return e
	}
	if string(packet[:n]) != msg {
		return fmt.Errorf("unexpected echo")
	}
	fmt.Println("echo-ok")
	return nil
}

func main() {
	if e := run(); e != nil {
		fmt.Fprintln(os.Stderr, e)
		os.Exit(1)
	}
}
