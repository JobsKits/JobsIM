require_relative 'SwiftTemplate'

root = File.expand_path('..', __dir__)
JobsIMSwiftTemplate.resolve(root)
project = File.join(root, 'JobsIM.xcodeproj')
abort 'Project generation failed' unless File.directory?(project) || system('ruby', File.join(__dir__, 'GenerateProject.rb'))
Dir.chdir(root) do
  abort 'CocoaPods installation failed' unless system('pod', 'install')
end
