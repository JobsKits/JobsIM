require 'fileutils'
require 'ipaddr'
require 'json'
require 'openssl'
require 'uri'

receipt = ENV['JOBS_IM_FRONTEND_BUILD_RECEIPT'].to_s
state = ENV['JOBS_IM_DEPLOY_STATE'].to_s
output = File.join(ENV.fetch('TARGET_BUILD_DIR'), ENV.fetch('UNLOCALIZED_RESOURCES_FOLDER_PATH'))

address = File.join(output, '部署地址.json')
certificate = File.join(output, '信任证书.crt')
if ENV['JOBS_IM_ALLOW_UNCONFIGURED_BUILD'] == '1' && ENV['PLATFORM_NAME'] == 'iphonesimulator' &&
   receipt.empty? && state.empty?
  FileUtils.rm_f([address, certificate])
  exit
end

def read_public_file(path, limit)
  abort "error: Missing or invalid deployment input: #{path}" unless File.file?(path) && !File.symlink?(path)
  bytes = File.binread(path, limit + 1)
  abort 'error: Deployment input exceeds size limit' if bytes.empty? || bytes.bytesize > limit
  bytes
end

begin
  if receipt.empty? && state.empty?
    repo = File.realpath(File.expand_path('../../../..', ENV.fetch('SRCROOT')))
    ref = File.join(repo, '.jobsim-local', 'instance.ref')
    key = OpenSSL::Digest::SHA256.hexdigest(repo)[0, 16]
    if File.exist?(ref) || File.symlink?(ref)
      parts = read_public_file(ref, 256).lines(chomp: true)
      abort 'error: 无效的 JobsIM 实例引用' unless
        File.stat(ref).uid == Process.uid && parts.length == 4 && parts[0] == 'JobsIM-instance-ref-v1' &&
        parts[1].match?(/\A[0-9a-f]{16}\z/) && parts[3] == Process.uid.to_s
      key = parts[1]
      expected_deployment = parts[2]
    end
    # MacOS 桌面也复用本脚本，移动端资料只供当前工作区的 iOS 构建使用。
    mobile = File.join(repo, '.jobsim-local', 'mobile')
    if %w[iphoneos iphonesimulator].include?(ENV['PLATFORM_NAME']) &&
       (File.exist?(mobile) || File.symlink?(mobile))
      abort 'error: 无效的 JobsIM 移动端资料目录' unless File.directory?(mobile) && File.realpath(mobile) == mobile
      receipt = File.join(mobile, '部署地址.json')
      mobile_ca = File.join(mobile, '信任证书.crt')
    else
      # 按目录判定冲突，不能因为一侧缺少收据就选中另一侧。
      support = File.join(Dir.home, 'Library', 'Application Support')
      roots = [File.join(support, 'JobsSoftwareProjects', 'IMServer'), File.join(support, 'JobsIM')]
      candidates = roots.map { |root| File.join(root, 'Instances', key) }
      present = candidates.select { |path| File.exist?(path) || File.symlink?(path) }
      abort 'error: 新旧目录都有同 ID 的 JobsIM 实例，请指定 JOBS_IM_FRONTEND_BUILD_RECEIPT' if present.length > 1
      state = present.first || candidates.first
      abort 'error: JobsIM 实例目录不能是符号链接' if File.symlink?(state)
    end
  end
  receipt = File.join(state, 'frontend-build.json') if receipt.empty?
  descriptor = JSON.parse(read_public_file(receipt, 4096))
  mode = descriptor.fetch('mode')
  origin = descriptor.fetch('url')
  id = descriptor.fetch('deploymentId')
  # 正式部署保存在独立的 -server 实例，现有 instance.ref 只指向默认调试实例。
  unless mobile_ca && mode == 'online'
    abort 'error: JobsIM 项目引用与部署身份不匹配' if expected_deployment && !expected_deployment.casecmp?(id)
  end
  url = URI.parse(origin)
  unless %w[debug online].include?(mode) && url.is_a?(URI::HTTPS) && url.host && !url.userinfo &&
         url.path.empty? && !url.query && !url.fragment && origin.match?(/:\d+\z/) &&
         (1..65535).cover?(url.port) && id.match?(/\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/i)
    abort 'error: Deployment receipt must identify the instance and its HTTPS origin with explicit port'
  end
  public_ca = nil
  if mode == 'debug'
    abort 'error: Use the Debug configuration for a local deployment receipt' unless ENV['CONFIGURATION'] == 'Debug'
    ca_path = ENV['JOBS_IM_FRONTEND_PUBLIC_CA_FILE'].to_s
    ca_path = mobile_ca || File.join(File.dirname(receipt), 'TLS', 'ca.crt') if ca_path.empty?
    bytes = read_public_file(ca_path, 65535)
    ca = OpenSSL::X509::Certificate.new(bytes)
    abort 'error: Only the deploy instance public CA certificate can be embedded' unless
      ca.to_pem.strip == bytes.gsub("\r\n", "\n").strip &&
      ca.extensions.any? { |ext| ext.oid == 'basicConstraints' && ext.value.include?('CA:TRUE') }
    if mobile_ca
      host = IPAddr.new(url.host)
      abort 'error: 移动端调试地址须使用本机私有 IPv4' unless host.ipv4? && host.private? && host.to_s == url.host
      abort 'error: 移动端公开 CA 与本轮部署指纹不符或已过期' unless
        descriptor.fetch('caSha256').delete(':').downcase == OpenSSL::Digest::SHA256.hexdigest(ca.to_der) &&
        (ca.not_before..ca.not_after).cover?(Time.now)
    end
    public_ca = ca.to_pem
  end
  if ENV['PLATFORM_NAME'] == 'iphonesimulator'
    require_relative 'SimulatorCapture/Build'
    SimulatorCapture.prepare
  end
  FileUtils.mkdir_p(output)
  File.binwrite(address, JSON.generate({ 'mode' => mode, 'url' => origin, 'deploymentId' => id }))
  public_ca ? File.binwrite(certificate, public_ca) : FileUtils.rm_f(certificate)
  puts "JobsIM #{mode} frontend deployment: #{origin}"
rescue JSON::ParserError, URI::InvalidURIError, IPAddr::InvalidAddressError, KeyError, NoMethodError, TypeError, OpenSSL::X509::CertificateError => error
  abort "error: Invalid JobsIM frontend build receipt (#{error.class})"
end
