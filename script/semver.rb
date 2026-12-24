require "date"
require "digest"
require "open3"
require "yaml"

module Semver
end

# The release half. check.rb loads the surface half itself.
%w[level version fragment repository stamp stamper release].each { |name| require_relative "semver/#{name}" }
