Pod::Spec.new do |spec|
  spec.name = 'JobsMobileDBExample'
  spec.version = '0.1.0-dev'
  spec.summary = 'JobsMobileDB 离线回执接入示例'
  spec.description = '在独立目录写入明文样例，重开数据库并核对待发送与已发送记录。'
  spec.homepage = 'https://jobskits.github.io/JobsIM/JobsMobileDB/'
  spec.license = { :type => 'Apache-2.0', :file => '../../../../LICENSE' }
  spec.author = { 'Jobs' => 'lg295060456@gmail.com' }
  spec.platform = :ios, '15.0'
  spec.requires_arc = true
  spec.source = { :path => '.' }
  spec.static_framework = true
  spec.source_files = 'OfflineReceipt.{h,m}'
  spec.public_header_files = 'OfflineReceipt.h'
  spec.frameworks = 'Foundation'
  spec.dependency 'JobsMobileDB'
end
