import Foundation

enum FileStatus {
    case waiting
    case converting
    case done(URL)
    case failed(String)
}

final class FileItem {
    let url: URL
    var status: FileStatus = .waiting

    init(url: URL) {
        self.url = url
    }

    var key: String { url.standardizedFileURL.path }

    /// 等待中或上次失败的文件，点「开始转换」时会（重新）转换。
    var needsConversion: Bool {
        switch status {
        case .waiting, .failed: return true
        default: return false
        }
    }
}

enum FileCollector {
    static let supportedExtensions: Set<String> = [
        "pdf", "docx", "pptx", "xlsx", "xls", "html", "csv", "txt", "epub",
    ]

    static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    /// 展开文件夹（递归）并按扩展名白名单过滤。返回 (支持的文件, 被忽略的数量)。
    static func collect(_ urls: [URL]) -> (files: [URL], ignored: Int) {
        var files: [URL] = []
        var ignored = 0
        let fm = FileManager.default
        for url in urls {
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
                ignored += 1
                continue
            }
            if isDir.boolValue {
                let keys: [URLResourceKey] = [.isRegularFileKey]
                guard let en = fm.enumerator(
                    at: url,
                    includingPropertiesForKeys: keys,
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                ) else { continue }
                var found: [URL] = []
                for case let child as URL in en {
                    let values = try? child.resourceValues(forKeys: Set(keys))
                    guard values?.isRegularFile == true else { continue }
                    if isSupported(child) {
                        found.append(child)
                    } else {
                        ignored += 1
                    }
                }
                found.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
                files.append(contentsOf: found)
            } else if isSupported(url) {
                files.append(url)
            } else {
                ignored += 1
            }
        }
        return (files, ignored)
    }
}
