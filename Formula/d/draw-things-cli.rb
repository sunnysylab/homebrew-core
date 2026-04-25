class DrawThingsCli < Formula
  desc "Local inference and LoRA training CLI for Draw Things"
  homepage "https://github.com/drawthingsai/draw-things-community"
  url "https://github.com/drawthingsai/draw-things-community/archive/refs/tags/v1.20260401.1.tar.gz"
  sha256 "6f334973fdfe7e500ee9d133d79e425c9d3e0a6087fd54100592aea458340d77"
  license "GPL-3.0-or-later"

  depends_on xcode: ["26.3", :build]
  depends_on :macos # needs CoreML and other Apple frameworks
  depends_on macos: :ventura

  uses_from_macos "swift" => :build

  def install
    system "swift", "build", "--disable-sandbox", "-c", "release", "--product", "draw-things-cli"
    bin.install ".build/release/draw-things-cli"

    generate_completions_from_executable(bin/"draw-things-cli", "completion")
  end

  test do
    assert_match "draw-things-cli", shell_output("#{bin}/draw-things-cli --help")
    assert_match "--model", shell_output("#{bin}/draw-things-cli generate --help")
    assert_match "Model utilities", shell_output("#{bin}/draw-things-cli models --help")
  end
end
