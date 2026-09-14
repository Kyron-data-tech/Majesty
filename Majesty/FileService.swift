import AppKit
import Foundation

final class FileService {
    private let fm = FileManager.default

    func url(for raw: String) -> URL {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = value.lowercased()
        if let standard = standardFolder(named: lower) { return standard }
        let expanded = NSString(string: value).expandingTildeInPath
        if expanded.hasPrefix("/") { return URL(fileURLWithPath: expanded) }
        return fm.homeDirectoryForCurrentUser.appendingPathComponent(expanded)
    }

    func openFolder(named name: String) throws {
        let folder = url(for: name)
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw MajestyError.fileNotFound(name)
        }
        NSWorkspace.shared.open(folder)
    }

    func createFolder(at rawPath: String) throws {
        let target = url(for: rawPath)
        if fm.fileExists(atPath: target.path) { throw MajestyError.fileAlreadyExists(target.path) }
        do {
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    func createTextFile(at rawPath: String, text: String?) throws {
        let target = url(for: rawPath)
        if fm.fileExists(atPath: target.path) { throw MajestyError.fileAlreadyExists(target.path) }
        do {
            try fm.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try (text ?? "").write(to: target, atomically: true, encoding: .utf8)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    func renameItem(at rawPath: String, to newNameOrPath: String) throws {
        let source = url(for: rawPath)
        guard fm.fileExists(atPath: source.path) else { throw MajestyError.fileNotFound(rawPath) }
        let destination: URL
        if newNameOrPath.contains("/") || newNameOrPath.hasPrefix("~") {
            destination = url(for: newNameOrPath)
        } else {
            destination = source.deletingLastPathComponent().appendingPathComponent(newNameOrPath)
        }
        try move(source: source, destination: destination)
    }

    func moveItem(at rawPath: String, to rawDestination: String) throws {
        let source = url(for: rawPath)
        guard fm.fileExists(atPath: source.path) else { throw MajestyError.fileNotFound(rawPath) }
        let destination = resolvedDestination(for: source, rawDestination: rawDestination)
        try move(source: source, destination: destination)
    }

    func copyItem(at rawPath: String, to rawDestination: String) throws {
        let source = url(for: rawPath)
        guard fm.fileExists(atPath: source.path) else { throw MajestyError.fileNotFound(rawPath) }
        let destination = resolvedDestination(for: source, rawDestination: rawDestination)
        if fm.fileExists(atPath: destination.path) { throw MajestyError.fileAlreadyExists(destination.path) }
        do {
            try fm.copyItem(at: source, to: destination)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    func duplicateItem(at rawPath: String) throws {
        let source = url(for: rawPath)
        guard fm.fileExists(atPath: source.path) else { throw MajestyError.fileNotFound(rawPath) }
        let base = source.deletingPathExtension().lastPathComponent
        let ext = source.pathExtension
        let parent = source.deletingLastPathComponent()
        var counter = 1
        var destination: URL
        repeat {
            let suffix = counter == 1 ? " copy" : " copy \(counter)"
            let filename = ext.isEmpty ? base + suffix : base + suffix + "." + ext
            destination = parent.appendingPathComponent(filename)
            counter += 1
        } while fm.fileExists(atPath: destination.path)
        do {
            try fm.copyItem(at: source, to: destination)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    func trashItem(at rawPath: String) throws {
        let source = url(for: rawPath)
        guard fm.fileExists(atPath: source.path) else { throw MajestyError.fileNotFound(rawPath) }
        do {
            try fm.trashItem(at: source, resultingItemURL: nil)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    func openLatest(in folderName: String) throws {
        let folder = url(for: folderName)
        guard let latest = latestFile(in: folder) else { throw MajestyError.fileNotFound("a recent file in \(folderName)") }
        NSWorkspace.shared.open(latest)
    }

    func revealLatest(in folderName: String) throws {
        let folder = url(for: folderName)
        guard let latest = latestFile(in: folder) else { throw MajestyError.fileNotFound("a recent file in \(folderName)") }
        NSWorkspace.shared.activateFileViewerSelecting([latest])
    }

    func findFirst(named query: String, in scope: String?) async throws -> URL {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { throw MajestyError.fileNotFound(query) }
        let roots = searchRoots(scope: scope)
        let lowerQuery = q.lowercased()

        let match: URL? = await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var candidates: [(score: Int, date: Date, url: URL)] = []
            var visited = 0
            let maxVisited = 80_000

            for root in roots {
                guard visited < maxVisited else { break }
                guard let enumerator = fm.enumerator(
                    at: root,
                    includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .nameKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants],
                    errorHandler: { _, _ in true }
                ) else { continue }

                while let item = enumerator.nextObject() as? URL {
                    visited += 1
                    if visited >= maxVisited { break }
                    if item.lastPathComponent == "Library" && item.deletingLastPathComponent() == fm.homeDirectoryForCurrentUser {
                        enumerator.skipDescendants()
                        continue
                    }
                    let name = item.lastPathComponent.lowercased()
                    guard name.contains(lowerQuery) else { continue }
                    let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey])
                    let exact = name == lowerQuery || item.deletingPathExtension().lastPathComponent.lowercased() == lowerQuery
                    let prefix = name.hasPrefix(lowerQuery)
                    let score = exact ? 100 : (prefix ? 75 : 50)
                    candidates.append((score, values?.contentModificationDate ?? .distantPast, item))
                    if candidates.count >= 250 { break }
                }
                if candidates.count >= 250 { break }
            }

            return candidates.sorted {
                if $0.score != $1.score { return $0.score > $1.score }
                return $0.date > $1.date
            }.first?.url
        }.value

        guard let match else { throw MajestyError.fileNotFound(query) }
        return match
    }

    private func move(source: URL, destination: URL) throws {
        if fm.fileExists(atPath: destination.path) { throw MajestyError.fileAlreadyExists(destination.path) }
        do {
            try fm.moveItem(at: source, to: destination)
        } catch {
            throw MajestyError.fileOperationFailed(error.localizedDescription)
        }
    }

    private func resolvedDestination(for source: URL, rawDestination: String) -> URL {
        let destination = url(for: rawDestination)
        var isDirectory: ObjCBool = false
        if fm.fileExists(atPath: destination.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return destination.appendingPathComponent(source.lastPathComponent)
        }
        if standardFolder(named: rawDestination.lowercased()) != nil {
            return destination.appendingPathComponent(source.lastPathComponent)
        }
        return destination
    }

    private func latestFile(in folder: URL) -> URL? {
        guard let items = try? fm.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }
        return items
            .compactMap { item -> (Date, URL)? in
                guard let values = try? item.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey]), values.isDirectory != true else { return nil }
                return (values.contentModificationDate ?? .distantPast, item)
            }
            .sorted { $0.0 > $1.0 }
            .first?.1
    }

    private func searchRoots(scope: String?) -> [URL] {
        if let scope, !scope.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [url(for: scope)]
        }
        var roots: [URL] = []
        for key in [FileManager.SearchPathDirectory.desktopDirectory, .downloadsDirectory, .documentDirectory] {
            if let folder = fm.urls(for: key, in: .userDomainMask).first { roots.append(folder) }
        }
        if let cloud = standardFolder(named: "icloud"), fm.fileExists(atPath: cloud.path) { roots.append(cloud) }
        for name in ["Developer", "Projects", "Code"] {
            let folder = fm.homeDirectoryForCurrentUser.appendingPathComponent(name, isDirectory: true)
            if fm.fileExists(atPath: folder.path) { roots.append(folder) }
        }
        var seen = Set<String>()
        return roots.filter { seen.insert($0.standardizedFileURL.path).inserted }
    }

    private func standardFolder(named raw: String) -> URL? {
        let name = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        switch name {
        case "home", "home folder", "my home": return fm.homeDirectoryForCurrentUser
        case "desktop", "my desktop": return fm.urls(for: .desktopDirectory, in: .userDomainMask).first
        case "documents", "document", "my documents": return fm.urls(for: .documentDirectory, in: .userDomainMask).first
        case "downloads", "download", "my downloads": return fm.urls(for: .downloadsDirectory, in: .userDomainMask).first
        case "pictures", "photos folder": return fm.urls(for: .picturesDirectory, in: .userDomainMask).first
        case "movies", "videos": return fm.urls(for: .moviesDirectory, in: .userDomainMask).first
        case "music", "music folder": return fm.urls(for: .musicDirectory, in: .userDomainMask).first
        case "applications", "apps", "applications folder": return URL(fileURLWithPath: "/Applications", isDirectory: true)
        case "icloud", "icloud drive": return fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        default: return nil
        }
    }
}
