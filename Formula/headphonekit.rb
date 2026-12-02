class Headphonekit < Formula
  desc "Menu-bar audio routing and Sony WH-1000XM6 controls"
  homepage "https://github.com/ComradeYanis/HeadphoneKit"
  url "https://github.com/ComradeYanis/HeadphoneKit/archive/14e04ef6744db62e31104f58198232dbd4d7d508.tar.gz"
  version "0.1.0"
  sha256 "670bbbee3cff35dd5c5fcd52fc8e53a2e57012d0ef7db6c744245102c90ead89"
  head "https://github.com/ComradeYanis/HeadphoneKit.git", branch: "main"

  depends_on xcode: ["16.0", :build]
  depends_on macos: :sequoia

  def install
    ENV.delete "HEADPHONEKIT_SIGN_IDENTITY"
    ENV.delete "HEADPHONEKIT_NOTARY_PROFILE"
    ENV["HEADPHONEKIT_SWIFTPM_UNDER_HOMEBREW"] = "1"

    output = buildpath/"brew-package"
    system "bash", "Scripts/package-macos.sh", output
    archives = output.glob("HeadphoneKit-*.zip")
    odie "Expected one native app archive" unless archives.one?

    expanded = buildpath/"brew-expanded"
    system "/usr/bin/ditto", "-x", "-k", archives.first, expanded
    prefix.install expanded/"HeadphoneKit.app"

    launcher = bin/"headphonekit"
    launcher.write <<~SH
      #!/bin/sh
      exec /usr/bin/open -a "#{opt_prefix}/HeadphoneKit.app"
    SH
    launcher.chmod 0755
  end

  def caveats
    <<~EOS
      Run `headphonekit` to open the menu-bar app.
    EOS
  end

  test do
    bundle = prefix/"HeadphoneKit.app"
    assert_predicate bin/"headphonekit", :executable?
    assert_equal "dev.headphonekit.mac", shell_output(
      "/usr/bin/plutil -extract CFBundleIdentifier raw -o - #{(bundle/"Contents/Info.plist").to_s.shellescape}",
    ).strip
    system "/usr/bin/codesign", "--verify", "--strict", bundle
  end
end
