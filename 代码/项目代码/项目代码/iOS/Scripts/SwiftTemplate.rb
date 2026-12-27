require 'pathname'

module JobsIMSwiftTemplate
  def self.resolve(project_root)
    explicit = ENV['JOBS_SWIFT_TEMPLATE'].to_s
    unless explicit.empty?
      candidate = Pathname.new(File.expand_path(explicit, project_root))
      unless available?(candidate)
        raise '请设置 JOBS_SWIFT_TEMPLATE 指向本人 Swift 基础工程'
      end
      return candidate.to_s
    end

    candidates = Pathname.new(project_root).ascend.map do |parent|
      candidate = parent.join('JobsBaseConfig/JobsBaseConfig@JobsSwiftBaseConfigDemo')
      candidate.realpath.to_s if available?(candidate)
    end.compact.uniq
    raise '找到多份本人 Swift 基础工程；请明确设置 JOBS_SWIFT_TEMPLATE' if candidates.length > 1
    candidates.first || raise('未找到同族 Swift 基础工程；请设置 JOBS_SWIFT_TEMPLATE')
  end

  def self.modules_path(root)
    template = Pathname.new(root)
    %w[JobsModules JobsByPods].map { |name| template.join(name) }.find(&:directory?)
  end

  def self.available?(candidate)
    candidate.join('Podfile.deps').file? && !modules_path(candidate).nil?
  end

  private_class_method :available?
end
