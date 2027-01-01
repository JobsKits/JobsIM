Pod::Spec.new do |spec|
  spec.name = 'JobsIMKitsObjC'
  spec.version = '0.1.0'
  spec.summary = 'Native Objective-C UIKit panels for authorized JobsIM conversations'
  spec.homepage = 'https://github.com/JobsKits/JobsIM'
  spec.license = { :type => 'Apache-2.0', :file => 'LICENSE' }
  spec.author = 'Jobs'
  spec.source = { :path => '.' }
  spec.ios.deployment_target = '16.0'
  spec.requires_arc = true
  spec.frameworks = ['UIKit']
  spec.source_files = 'Core/**/*.{h,m}'
  spec.public_header_files = 'Core/**/*.h'
  spec.header_dir = 'JobsIMKitsObjC'
  spec.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
