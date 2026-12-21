Pod::Spec.new do |spec|
  spec.name                  = 'JobsRemoteKits'
  spec.version               = '0.1.0-dev'
  spec.summary               = '本地屏幕协作授权、输入校验与坐标换算'
  spec.homepage              = 'https://example.local/JobsRemoteKits'
  spec.license               = { :type => 'Unknown' }
  spec.author                = { 'Jobs' => 'lg295060456@gmail.com' }
  spec.ios.deployment_target = '15.0'
  spec.osx.deployment_target = '12.0'
  spec.source                = { :path => '.' }
  spec.swift_version         = '5.9'
  spec.static_framework      = true

  # 两种包管理器共用同一份 Swift 封装及原生库。
  spec.source_files          = "Sources/JobsRemoteKits/RemoteSession.swift"
  spec.vendored_frameworks   = "CJobsRemoteKits.xcframework"
  spec.pod_target_xcconfig   = { 'DEFINES_MODULE' => 'YES' }
end
