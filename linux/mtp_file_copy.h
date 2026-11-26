#ifndef USB_MTP_CLIENT_MTP_FILE_COPY_H_
#define USB_MTP_CLIENT_MTP_FILE_COPY_H_

#include <fcntl.h>
#include <linux/fs.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

#include <array>
#include <atomic>
#include <cerrno>
#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <filesystem>
#include <optional>
#include <string>

namespace usb_mtp {

struct FileCopyResult {
  const char *error = nullptr;
  int64_t bytes = 0;
  int system_error = 0;
};

template <typename Progress>
FileCopyResult CopyFile(const std::filesystem::path &source,
                        const std::filesystem::path &destination,
                        bool overwrite, const std::atomic_bool &cancelled,
                        Progress report) {
  struct Descriptor {
    int fd;
    ~Descriptor() {
      if (fd >= 0)
        close(fd);
    }
  };
  if (cancelled.load())
    return {"cancelled"};
  Descriptor input{open(source.c_str(), O_RDONLY | O_CLOEXEC | O_NONBLOCK)};
  if (input.fd == -1)
    return {"read_failed", 0, errno};
  struct stat info{};
  if (fstat(input.fd, &info) != 0)
    return {"read_failed", 0, errno};
  if (!S_ISREG(info.st_mode))
    return {"invalid_path"};
  const std::optional<int64_t> total =
      info.st_size >= 0 ? std::optional<int64_t>(info.st_size) : std::nullopt;

  struct TemporaryPath {
    std::string path;
    bool active = false;
    ~TemporaryPath() {
      if (active)
        unlink(path.c_str());
    }
  } temporary{(destination.parent_path() / ".usb-mtp-XXXXXX").string()};
  Descriptor output{mkostemp(temporary.path.data(), O_CLOEXEC)};
  if (output.fd == -1)
    return {"write_failed", 0, errno};
  temporary.active = true;

  std::array<char, 128 * 1024> buffer;
  int64_t copied = 0;
  auto last_report = std::chrono::steady_clock::time_point{};
  for (;;) {
    if (cancelled.load())
      return {"cancelled"};
    const auto count = read(input.fd, buffer.data(), buffer.size());
    if (count == 0)
      break;
    if (count < 0) {
      if (errno == EINTR)
        continue;
      return {"read_failed", 0, errno};
    }
    for (ssize_t offset = 0; offset < count;) {
      if (cancelled.load())
        return {"cancelled"};
      const auto written =
          write(output.fd, buffer.data() + offset, count - offset);
      if (written < 0 && errno == EINTR)
        continue;
      if (written <= 0)
        return {"write_failed", 0, written < 0 ? errno : EIO};
      offset += written;
    }
    copied += count;
    const auto now = std::chrono::steady_clock::now();
    if (now - last_report >= std::chrono::milliseconds(100)) {
      report(copied, total);
      last_report = now;
    }
  }
  if (total && copied != *total)
    return {"read_failed"};
  if (fsync(output.fd) != 0)
    return {"write_failed", 0, errno};
  const int closed = close(output.fd);
  output.fd = -1;
  if (closed != 0)
    return {"write_failed", 0, errno};
  if (cancelled.load())
    return {"cancelled"};

  // RENAME_NOREPLACE checks for a collision atomically with publication.
  const auto renamed =
      overwrite ? rename(temporary.path.c_str(), destination.c_str())
                : syscall(SYS_renameat2, AT_FDCWD, temporary.path.c_str(),
                          AT_FDCWD, destination.c_str(), RENAME_NOREPLACE);
  if (renamed != 0) {
    const int error = errno;
    return {error == EEXIST ? "destination_exists" : "write_failed", 0, error};
  }
  temporary.active = false;
  report(copied, total);
  return {nullptr, copied};
}

} // namespace usb_mtp

#endif
