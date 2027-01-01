Pod::Spec.new do |spec|
  spec.name                  = 'JobsRemoteKitsExample'
  spec.version               = '0.1.0-dev'
  spec.summary               = '通过本地 Pod 验证共享画面的坐标映射'
  spec.homepage              = 'https://example.local/JobsRemoteKits'
  spec.license               = { :type => 'Unknown' }
  spec.author                = { 'Jobs' => 'lg295060456@gmail.com' }
  spec.ios.deployment_target = '15.0'
  spec.osx.deployment_target = '12.0'
  spec.source                = { :path => '.' }
  spec.swift_version         = '5.9'
  spec.static_framework      = true
  spec.source_files          = 'CoordinateExample.swift'
  spec.dependency 'JobsRemoteKits'
  spec.pod_target_xcconfig   = { 'DEFINES_MODULE' => 'YES' }
end
