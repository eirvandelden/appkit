# Steep checks the generated sig/ (what ships in the gem) against app/ and lib/.
# Regenerate it first with `bundle exec rake rbs:generate`.
target :appkit do
  signature "sig"

  check "app"
  check "lib"
end

# The release tooling in script/ (standard library only), checked against its inline #: signatures.
target :semver do
  library "date", "digest", "open3", "yaml"

  check "script/semver.rb", inline: true
  check "script/semver", inline: true
end
