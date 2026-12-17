require 'fileutils'
require 'json'
require 'openssl'
require 'uri'

receipt = ENV['JOBS_IM_FRONTEND_BUILD_RECEIPT'].to_s
if receipt.empty?
  repo = File.realpath(File.expand_path('../../../..', ENV.fetch('SRCROOT')))
  ref = File.join(repo, '.jobsim-local', 'instance.ref')
  id = OpenSSL::Digest::SHA256.hexdigest(repo)[0, 16]
  if File.file?(ref) && !File.symlink?(ref) && File.stat(ref).uid == Process.uid
    parts = File.readlines(ref, chomp: true)
    id = parts[1] if parts[0] == 'JobsIM-instance-ref-v1' && parts[1]&.match?(/\A[0-9a-f]{16}\z/) && parts[3] == Process.uid.to_s
  end
  state = ENV['JOBS_IM_DEPLOY_STATE'].to_s
  if state.empty?
    state = File.join(Dir.home, 'Library', 'Application Support', 'JobsIM', 'Instances', id)
  end
  receipt = File.join(state, 'frontend-build.json')
end

output = File.join(ENV.fetch('TARGET_BUILD_DIR'), ENV.fetch('UNLOCALIZED_RESOURCES_FOLDER_PATH'))

address = File.join(output, '部署地址.json')
certificate = File.join(output, '信任证书.crt')
if ENV['JOBS_IM_ALLOW_UNCONFIGURED_BUILD'] == '1' && ENV['PLATFORM_NAME'] == 'iphonesimulator' &&
   ENV['JOBS_IM_FRONTEND_BUILD_RECEIPT'].to_s.empty?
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
  descriptor = JSON.parse(read_public_file(receipt, 4096))
  mode = descriptor.fetch('mode')
  origin = descriptor.fetch('url')
  id = descriptor.fetch('deploymentId')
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
    ca_path = File.join(File.dirname(receipt), 'TLS', 'ca.crt') if ca_path.empty?
    bytes = read_public_file(ca_path, 65535)
    ca = OpenSSL::X509::Certificate.new(bytes)
    abort 'error: Only the deploy instance public CA certificate can be embedded' unless
      ca.to_pem.strip == bytes.gsub("\r\n", "\n").strip &&
      ca.extensions.any? { |ext| ext.oid == 'basicConstraints' && ext.value.include?('CA:TRUE') }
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
rescue JSON::ParserError, URI::InvalidURIError, KeyError, NoMethodError, TypeError, OpenSSL::X509::CertificateError => error
  abort "error: Invalid JobsIM frontend build receipt (#{error.class})"
end
