# 复用 iOS 部署收据校验，仅将本端允许的公开字段写入已签名资源目录。
require 'fileutils'
require 'json'
require 'openssl'
require 'tmpdir'
require 'uri'

output = File.join(ENV.fetch('TARGET_BUILD_DIR'), ENV.fetch('UNLOCALIZED_RESOURCES_FOLDER_PATH'))
address = '部署地址.json'
certificate = '信任证书.crt'
[address, certificate].each do |name|
  path = File.join(output, name)
  File.unlink(path) if File.exist?(path) || File.symlink?(path)
end
exit unless ENV.fetch('CONFIGURATION') == 'Debug'

local = %w[JOBS_IM_FRONTEND_BUILD_RECEIPT JOBS_IM_DEPLOY_STATE JOBS_IM_FRONTEND_PUBLIC_CA_FILE].all? do |key|
  ENV[key].to_s.empty?
end
if local && ENV['JOBS_IM_ALLOW_UNCONFIGURED_BUILD'] == '1'
  puts 'JobsIM Debug 隔离构建，未嵌入部署资料'
  exit
end

Dir.mktmpdir('jobsim-mac-') do |stage|
  config = { 'TARGET_BUILD_DIR' => stage, 'UNLOCALIZED_RESOURCES_FOLDER_PATH' => 'Resources' }
  script = File.expand_path('../../../移动端代码/iOS/Scripts/EmbedDeployment.rb', __dir__)
  abort 'error: JobsIM 调试连接配置不可用，请先部署后端' unless
    system(config, '/usr/bin/ruby', script, out: File::NULL)

  resources = File.join(stage, 'Resources')
  data = JSON.parse(File.binread(File.join(resources, address)))
  if data.fetch('mode') == 'debug'
    host = URI.parse(data.fetch('url')).host
    octets = host.split('.', -1).map(&:to_i)
    private_ip = octets[0] == 10 || octets[0, 2] == [192, 168] ||
                 (octets[0] == 172 && (16..31).cover?(octets[1]))
    abort 'error: 调试根证书只适用于本地私有 IPv4 地址' unless
      octets.length == 4 && octets.join('.') == host && octets.all? { |n| (0..255).cover?(n) } && private_ip
    pem = File.binread(File.join(resources, certificate))
    ca = OpenSSL::X509::Certificate.new(pem)
    abort 'error: 调试根证书不在有效期内' unless (ca.not_before..ca.not_after).cover?(Time.now)
    data['caSha256'] = OpenSSL::Digest::SHA256.hexdigest(ca.to_der)
    if local
      # 只记录实例目录标识。移到其他电脑后，仍可使用包内这一对地址与证书。
      repo = File.realpath(File.expand_path('../../../..', ENV.fetch('SRCROOT')))
      ref = File.join(repo, '.jobsim-local', 'instance.ref')
      key = OpenSSL::Digest::SHA256.hexdigest(repo)[0, 16]
      if File.exist?(ref) || File.symlink?(ref)
        abort 'error: 无效的 JobsIM 实例引用' unless
          File.file?(ref) && !File.symlink?(ref) && File.stat(ref).uid == Process.uid && File.size(ref) <= 256
        rows = File.readlines(ref, chomp: true)
        abort 'error: JobsIM 项目引用与部署身份不匹配' unless
          rows.length == 4 && rows[0] == 'JobsIM-instance-ref-v1' && rows[1].match?(/\A[0-9a-f]{16}\z/) &&
          rows[2].casecmp?(data.fetch('deploymentId')) && rows[3] == Process.uid.to_s
        key = rows[1]
      end
      data['localInstance'] = key
    end
  else
    data['tlsTrust'] = 'system'
  end
  FileUtils.mkdir_p(output)
  File.binwrite(File.join(output, certificate), pem) if pem
  File.binwrite(File.join(output, address), JSON.generate(data))
  puts 'JobsIM Debug 已注入公开部署资料'
end
