# 启动时只建立本机控制通道。只有已安装的 JobsIM 模拟器发起或接听时才申请采集权限。
require 'digest'
require 'fileutils'
require 'tmpdir'
require 'openssl'

module SimulatorCapture
  # 优先复用本工程团队的开发签名，保持系统隐私授权在助手更新后的应用身份稳定。
  def self.signing_identity
    team = ENV['DEVELOPMENT_TEAM'].to_s
    if team.empty?
      project = File.expand_path('../../JobsIM.xcodeproj/project.pbxproj', __dir__)
      team = File.read(project)[/DEVELOPMENT_TEAM = (\w+);/, 1] if File.file?(project)
    end
    return '-' if team.to_s.empty?
    identities = `/usr/bin/security find-identity -v -p codesigning`.lines.reject { |line| line.include?('CSSMERR') }.join
    certs = `/usr/bin/security find-certificate -a -c "Apple Development:" -p`
    certs.scan(/-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----/m).each do |pem|
      cert = OpenSSL::X509::Certificate.new(pem)
      next unless cert.subject.to_a.assoc('OU')&.at(1) == team
      sha = OpenSSL::Digest::SHA1.hexdigest(cert.to_der).upcase
      return sha if identities.include?(sha)
    end
    '-'
  end

  def self.prepare
    root = File.join(Dir.home, 'Library', 'Application Support', 'JobsIM', 'SimulatorCapture')
    FileUtils.mkdir_p(root, mode: 0o700)
    File.open(File.join(root, '.build.lock'), File::RDWR | File::CREAT, 0o600) do |lock|
      lock.flock(File::LOCK_EX)
      app = File.join(root, 'JobsIMCapture.app')
      sources = %w[JobsIMCapture.swift SimulatorBroker.swift].map { |name| File.join(__dir__, name) }
      info = File.join(__dir__, 'Info.plist')
      stamp = File.join(root, '.build')
      arch = `/usr/bin/uname -m`.strip
      identity = signing_identity
      digest = Digest::SHA256.hexdigest(([__FILE__, info] + sources).map { |path| File.binread(path) }.join + arch + identity)
      unless File.file?(stamp) && File.read(stamp) == digest &&
             system('/usr/bin/codesign', '--verify', '--strict', app)
        Dir.mktmpdir('build-', root) do |tmp|
          bundle = File.join(tmp, File.basename(app))
          contents = File.join(bundle, 'Contents')
          bin = File.join(contents, 'MacOS')
          FileUtils.mkdir_p(bin)
          FileUtils.cp(info, contents)
          sdk = `/usr/bin/xcrun --sdk macosx --show-sdk-path`.strip
          abort 'error: Missing Mac SDK' unless File.directory?(sdk)
          env = { 'SDKROOT' => sdk, 'IPHONEOS_DEPLOYMENT_TARGET' => nil, 'MACOSX_DEPLOYMENT_TARGET' => nil }
          abort 'error: Cannot build JobsIMCapture' unless system(
            env, '/usr/bin/xcrun', '--sdk', 'macosx', 'swiftc', '-parse-as-library', '-O',
            '-target', "#{arch}-apple-macosx14.0", '-sdk', sdk, '-D', 'JOBS_IM_CAPTURE_BROKER',
            *sources, '-o', File.join(bin, 'JobsIMCapture')
          )
          abort 'error: Cannot sign JobsIMCapture' unless system(
            '/usr/bin/codesign', '--force', '--timestamp=none', '--sign', identity, bundle
          )
          File.rename(app, File.join(tmp, 'previous.app')) if File.exist?(app)
          File.rename(bundle, app)
          File.write(stamp, digest)
        end
      end
      warn 'warning: Open JobsIMCapture on the Mac before calling' unless system('/usr/bin/open', '-g', app)
    end
  end
end

SimulatorCapture.prepare if $PROGRAM_NAME == __FILE__
