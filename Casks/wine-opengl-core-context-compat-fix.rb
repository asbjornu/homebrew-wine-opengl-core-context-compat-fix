cask "wine-opengl-core-context-compat-fix" do
  version "11.0_1"
  sha256 "b50dc50ec7f41d58b115a6b685d4d1315ba3c797bd3aa0f49213f2703cb82388"

  # Current winehq packages are deprecated and these are packages from
  # the new maintainers that will eventually be pushed to Winehq.
  # See https://www.winehq.org/pipermail/wine-devel/2021-July/191504.html
  url "https://github.com/Gcenx/macOS_Wine_builds/releases/download/#{version}/wine-stable-#{version}-macos-x64.tar.xz"
  name "WineHQ-stable (macOS OpenGL core-context patch)"
  desc "Compatibility layer to run Windows applications"
  homepage "https://wiki.winehq.org/MacOS"

  # Not every GitHub release provides a `wine-stable` file, so we check multiple
  # recent releases instead of only the "latest" release.
  livecheck do
    url :url
    regex(/^v?(\d+(?:[._-]\d+)+)$/i)
    strategy :github_releases do |json, regex|
      file_regex = /^wine[._-]stable[._-].*?$/i

      json.map do |release|
        next if release["draft"] || release["prerelease"]
        next unless release["assets"]&.any? { |asset| asset["name"]&.match?(file_regex) }

        match = release["tag_name"]&.match(regex)
        next if match.blank?

        match[1]
      end
    end
  end

  conflicts_with cask: [
    "wine-stable",
    "wine@devel",
    "wine@staging",
  ]
  depends_on :macos

  app "Wine Stable.app"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/start/bin/appdb"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/start/bin/winehelp"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/msidb"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/msiexec"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/notepad"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/regedit"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/regsvr32"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/wine"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/wineboot"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/winecfg"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/wineconsole"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/winedbg"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/winefile"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/winemine"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/winepath"
  binary "#{appdir}/Wine Stable.app/Contents/Resources/wine/bin/wineserver"

  postflight_steps do
    # Avoid the Gatekeeper hang seen on first launch of this unsigned build.
    run "/usr/bin/xattr",
        args:         ["-dr", "com.apple.quarantine", "{{appdir}}/Wine Stable.app"],
        must_succeed: false

    # Allow Wine's macOS driver to create the OpenGL 3.3 core context these
    # demos request without the forward-compatible flag.
    run "/usr/bin/perl",
        args:           ["-MDigest::SHA=sha256_hex", "-e", <<~'PERL', "winemac.so"],
          my ($f) = @ARGV;
          open my $fh, "<:raw", $f or die "open $f: $!";
          local $/; my $b = <$fh>; close $fh;
          my $off = 0x31b6b;
          my $sig = substr($b, $off, 4);
          if ($sig eq "\xeb\x20\xf6\x05") {
            print "winemac.so patch already applied\n";
            exit 0;
          }
          if (sha256_hex($b) ne $ENV{EXPECTED_SHA} || $sig ne "\x74\x20\xf6\x05") {
            die "winemac.so does not match the Wine build this patch targets; update the local cask.\n";
          }
          open my $bak, ">:raw", "$f.orig" or die $!;
          print $bak $b;
          close $bak;
          substr($b, $off, 1) = "\xeb";
          open my $out, ">:raw", $f or die $!;
          print $out $b;
          close $out;
          print "Patched winemac.so for macOS OpenGL 3.3 core contexts\n";
        PERL
        env:            { "EXPECTED_SHA" => "7687c4095ea6dba1761052ac19d46db3409a36f2bc827b79c6e32bf779df59f4" },
        chdir:          "{{appdir}}/Wine Stable.app/Contents/Resources/wine/lib/wine/x86_64-unix",
        writable_paths: ["{{appdir}}/Wine Stable.app/Contents/Resources/wine/lib/wine/x86_64-unix"],
        print_stdout:   true

    run "/usr/bin/codesign",
        args:           ["--force", "-s", "-", "winemac.so"],
        chdir:          "{{appdir}}/Wine Stable.app/Contents/Resources/wine/lib/wine/x86_64-unix",
        writable_paths: ["{{appdir}}/Wine Stable.app/Contents/Resources/wine/lib/wine/x86_64-unix"]
  end

  zap trash: [
        "~/.local/share/applications/wine*",
        "~/.local/share/icons/hicolor/**/application-x-wine*",
        "~/.local/share/mime/application/x-wine*",
        "~/.local/share/mime/packages/x-wine*",
        "~/.wine",
        "~/Library/Saved Application State/org.winehq.wine-stable.wine.savedState",
      ],
      rmdir: [
        "~/.local/share/applications",
        "~/.local/share/icons",
        "~/.local/share/mime",
      ]

  caveats do
    requires_rosetta
  end
end
