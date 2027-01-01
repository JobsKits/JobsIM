Pod::Spec.new do |spec|
  spec.name = 'JobsIMKitsSwift'
  spec.version = '0.1.0'
  spec.summary = 'Native Swift UIKit panels for authorized JobsIM conversations'
  spec.homepage = 'https://github.com/JobsKits/JobsIM'
  spec.license = { :type => 'Apache-2.0', :file => 'LICENSE' }
  spec.author = 'Jobs'
  spec.source = { :path => '.' }
  spec.ios.deployment_target = '16.0'
  spec.swift_version = '6.0'
  spec.frameworks = ['UIKit']
  spec.source_files = 'Core/**/*.swift'
  spec.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
