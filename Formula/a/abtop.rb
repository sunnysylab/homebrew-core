class Abtop < Formula
  desc "AI agent monitor for your terminal"
  homepage "https://github.com/graykode/abtop"
  url "https://github.com/graykode/abtop/archive/refs/tags/v0.2.12.tar.gz"
  sha256 "0eb1620b5c25507fd62275a7149c8cfde3ebc1ce293daa92e211c8b9f1bfac7d"
  license "MIT"

  depends_on "rust" => :build

  def install
    system "cargo", "install", *std_cargo_args(path: ".")
  end

  test do
    assert_match "abtop #{version}", shell_output("#{bin}/abtop --version")
  end
end
