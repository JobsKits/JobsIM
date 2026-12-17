require_relative 'JobsPodspecKit'

Pod::Spec.new do |spec|
  spec.name = 'JobsMobileDB'
  spec.module_name = 'JobsMobileDBKit'
  spec.version = '0.1.0-dev'
  spec.summary = 'JobsMobileDB 本地数据库与离线回执'
  spec.description = '提供 Swift 异步读写、Objective-C 连接和离线消息样例，共用同一份数据库核心。'
  spec.homepage = 'https://github.com/JobsKits/JobsIM'
  spec.license = { :type => 'Apache-2.0', :file => 'LICENSE' }
  spec.author = { 'Jobs' => 'lg295060456@gmail.com' }
  spec.platform = :ios, '15.0'
  spec.requires_arc = true
  spec.source = { :path => '.' }
  spec.swift_version = '6.0'
  spec.static_framework = true

  spec.source_files = 'Core/**/*.{swift,h,m}'
  spec.public_header_files = 'Core/JMDBConnection.h', 'Core/jmdb_demo.h'
  spec.private_header_files = 'Core/jmdb.h'
  spec.vendored_frameworks = 'JobsMobileDB.xcframework'
  spec.frameworks = ['Foundation']
  spec.libraries = ['c++']

  JobsPodspecKitForJobsMobileDB.apply_standard_exclude_files(spec)
  JobsPodspecKitForJobsMobileDB.apply_standard_xcconfig(
    spec,
    pod_target_xcconfig: JobsPodspecKitForJobsMobileDB.standard_pod_target_xcconfig.merge(
      'HEADER_SEARCH_PATHS' => '$(inherited) "$(PODS_TARGET_SRCROOT)/Core"'
    )
  )

  spec.test_spec 'Stability' do |test_spec|
    test_spec.source_files = 'Tests/**/*Tests.swift'
    test_spec.exclude_files = []
    test_spec.frameworks = 'XCTest'
  end
end
