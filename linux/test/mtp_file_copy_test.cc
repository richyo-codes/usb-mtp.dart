#include "../mtp_file_copy.h"

#include <cassert>
#include <fstream>
#include <iterator>

int main() {
  char directory[] = "/tmp/usb-mtp-copy-test-XXXXXX";
  assert(mkdtemp(directory));
  const std::filesystem::path root(directory);
  const auto source = root / "source";
  const auto destination = root / "destination";
  const std::string content(350000, 'm');
  std::ofstream(source, std::ios::binary) << content;
  std::ofstream(destination) << "original";

  const auto read = [](const auto &path) {
    std::ifstream stream(path, std::ios::binary);
    return std::string(std::istreambuf_iterator<char>(stream), {});
  };
  std::atomic_bool cancelled{false};
  const auto ignore = [](int64_t, std::optional<int64_t>) {};
  auto result =
      usb_mtp::CopyFile(source, destination, false, cancelled, ignore);
  assert(result.error && std::string(result.error) == "destination_exists");
  assert(read(destination) == "original");

  int64_t previous = 0;
  result = usb_mtp::CopyFile(
      source, destination, true, cancelled, [&](auto bytes, auto total) {
        assert(bytes >= previous &&
               total == static_cast<int64_t>(content.size()));
        previous = bytes;
        cancelled.store(true);
      });
  assert(result.error && std::string(result.error) == "cancelled");
  assert(read(destination) == "original");

  cancelled.store(false);
  result = usb_mtp::CopyFile(source, destination, true, cancelled, ignore);
  assert(!result.error && result.bytes == static_cast<int64_t>(content.size()));
  assert(read(destination) == content);

  const auto empty = root / "empty";
  std::ofstream{source, std::ios::trunc};
  result = usb_mtp::CopyFile(source, empty, false, cancelled, ignore);
  assert(!result.error && result.bytes == 0 && std::filesystem::exists(empty));
  for (const auto &entry : std::filesystem::directory_iterator(root)) {
    assert(entry.path() == source || entry.path() == destination ||
           entry.path() == empty);
  }
  std::filesystem::remove_all(root);
}
