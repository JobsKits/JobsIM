Pod::Spec.new do |spec|
  spec.name                = 'JobsMobileDBModule'
  spec.version             = '0.1.0-dev'
  spec.summary             = 'JobsMobileDB demo for the Jobs React Native app.'
  spec.homepage            = 'https://github.com/JobsKits/JobsRNBaseConfigDemo'
  spec.license             = { :type => 'Apache-2.0', :file => 'LICENSE' }
  spec.author              = 'Jobs'
  spec.source              = { :path => '.' }
  spec.platform            = :ios, '16.4'
  spec.swift_version       = '5.9'
  spec.static_framework    = true
  spec.source_files        = 'JobsMobileDBModule.swift'
  spec.vendored_frameworks = 'JobsMobileDB.xcframework'
  spec.libraries           = 'c++'
  spec.dependency 'ExpoModulesCore'
end
