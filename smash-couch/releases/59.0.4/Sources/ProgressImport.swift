import Foundation

extension ProgressLibrary {
    private var gameFiles:URL { support.appendingPathComponent("Games") }

    func baseGame() throws -> URL? {
        if try !Files.exists(gameFiles) {return nil}
        var games:[URL]=[]
        let checker=SetupStore(root:support)
        func collect(_ folder:URL,depth:Int) throws {
            guard depth < 7 else {throw Files.unsafePath}
            for target in try Files.items(folder) {
                let attr=try target.resourceValues(forKeys:[.isSymbolicLinkKey,.isDirectoryKey])
                if attr.isSymbolicLink == true {continue}
                if attr.isDirectory == true {
                    try collect(target,depth:depth+1)
                } else if target.lastPathComponent.lowercased().contains(Files.title),
                          ["nsp","xci"].contains(target.pathExtension.lowercased()),
                          (try? checker.checkGame(target)) != nil {
                    games.append(target)
                }
            }
        }
        try collect(gameFiles,depth:0)
        return games.count == 1 ? games.first : nil
    }

    // Imported save folders never supply executable files, settings, keys,
    // firmware or paths to external content. Only the known local installation
    // is eligible to fill the portable setup form.
    func importSettings(from chosen:SavedGame,into store: SetupStore) throws {
        // The place the save came from first, then the profile in use, then earlier versions' folders. The profile in
        // use counts even if its save is damaged: that is when someone restores a backup.
        var locals=[previous,portable,support]
        if let bytes=try? Files.small(pointer,limit:256), let id=try? JSONDecoder().decode(UUID.self,from:bytes) {locals.insert(space(id),at:0)}
        let origin=locals.filter{$0.appendingPathComponent("Data").path == chosen.data.path}
        let knownRoots=origin+locals.filter{!origin.contains($0)}
        if let game=try baseGame() ?? knownRoots.lazy.compactMap({try? SetupStore(root:$0).game()}).first {
            try JSONEncoder().encode(game.path).write(to:store.selection,options:.withoutOverwriting)
        }
        for source in knownRoots {
            let src=SetupStore(root:source)
            if try Files.exists(src.keys), let key=try? src.checkKeys(src.keys) {
                try Files.privateFolder(store.keys.deletingLastPathComponent())
                try key.write(to:store.keys,options:.withoutOverwriting)
                try FileManager.default.setAttributes([.posixPermissions:0o600],ofItemAtPath:store.keys.path)
                guard try store.checkKeys(store.keys)==key else {throw Files.changed}
                break
            }
        }
        for source in knownRoots {
            let src=SetupStore(root:source)
            if try Files.exists(src.firmware), (try? src.checkFirmware(src.firmware)) != nil {
                try Files.copy(["bis/system/Contents/registered"],from:src.data,to:store.data)
                try store.checkFirmware(store.firmware)
                break
            }
        }
        // Keep update and DLC paths together. Never run an add-on supplied by
        // a backup, or accept a path outside this Mac's own game library.
        // A folder with an outdated list must not hide a good one, but a save never quietly loses its add-ons.
        var outdated:Error?
        for source in knownRoots {
            let src=source.appendingPathComponent("Data")
            let refs:[String]
            do {refs=try contentReferences(in:src)} catch {outdated=outdated ?? error;continue}
            if !refs.isEmpty {
                try Files.copy(refs,from:src,to:store.data)
                guard try contentReferences(in:store.data)==refs else {throw Files.changed}
                outdated=nil
                break
            }
        }
        if let outdated {throw outdated}
        for source in knownRoots where source.path != support.path {
            let prefs=source.appendingPathComponent("lobby-preferences.json")
            if try Files.exists(prefs) {
                guard let bytes=try? Files.small(prefs,limit:8192) else {continue}
                // Damaged names are no reason to refuse a saved game.
                guard (try? JSONDecoder().decode(LobbyPreferences.self,from:bytes))?.isValid == true else {continue}
                try bytes.write(to:store.root.appendingPathComponent("lobby-preferences.json"),options:.withoutOverwriting)
                break
            }
        }
    }

    func contentReferences(in data:URL)throws->[String]{
        let prefix="games/"+Files.title+"/"
        var references:[String]=[]
        let error=LobbyError("Your game update or add-ons have moved. Put them back, then try again. Your original save is safe.")
        func validPath(_ path:String) throws {
            let file=URL(fileURLWithPath:path).standardizedFileURL
            guard path==file.path, file.path.hasPrefix(gameFiles.path+"/"),
                  ["nsp","xci"].contains(file.pathExtension.lowercased()),
                  try Files.length(file)>0 else {throw error}
        }
        for name in ["updates.json","dlc.json"] {
            let path=prefix+name
            let file=data.appendingPathComponent(path)
            if try !Files.exists(file) { continue }
            let json=try JSONSerialization.jsonObject(with:Files.small(file))
            if name=="updates.json" {
                guard let rec=json as? [String:Any],let files=rec["paths"] as? [String] else {throw error}
                for path in files {try validPath(path)}
                if let path=rec["selected"] as? String,!path.isEmpty {
                    guard files.contains(path) else {throw error}
                }
            } else {
                guard let entries=json as? [[String:Any]] else {throw error}
                for item in entries {
                    guard let path=item["path"] as? String,let list=item["dlc_nca_list"] as? [[String:Any]] else {throw error}
                    try validPath(path)
                    for entry in list {
                        guard let sub=entry["path"] as? String,!sub.contains(".."),!sub.contains("\\"),
                            sub.lowercased().hasSuffix(".nca"),entry["is_enabled"] is Bool, entry["title_id"] is NSNumber else {throw error}
                    }
                }
            }
            references.append(path)
        }
        return references
    }
}

