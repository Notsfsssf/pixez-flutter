//
//  DocumentHandler.swift
//  Runner
//
//  Created by Perol Notsf on 2023/7/28.
//

import Foundation
import Photos
#if os(iOS)
import Flutter
#elseif os(macOS)
import FlutterMacOS
#endif

struct DocumentHandler: DocumentApi {
    func save(data: FlutterStandardTypedData, name: String, saveMode: Int64, clearOld: Bool) async -> Bool {
        Self.save(data.data, name: name, in: name.contains("sanity") ? "pxez_sanity" : "pxez")
        return true
    }

    func saveFromPath(sourcePath: String, name: String, saveMode: Int64, clearOld: Bool) async -> Bool {
        if permissionStatus() != true {
            guard await requestPermission() == true else { return false }
        }

        let albumName = name.contains("sanity") ? "pxez_sanity" : "pxez"
        let library = PHPhotoLibrary.shared()
        do {
            if Self.findAlbum(name: albumName) == nil {
                try await library.performChanges {
                    PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
                }
            }
            guard let album = Self.findAlbum(name: albumName) else { return false }
            let fileURL = URL(fileURLWithPath: sourcePath)
            guard FileManager.default.isReadableFile(atPath: fileURL.path) else { return false }

            try await library.performChanges {
                let options = PHAssetResourceCreationOptions()
                options.originalFilename = (name as NSString).lastPathComponent
                let asset = PHAssetCreationRequest.forAsset()
                asset.addResource(with: .photo, fileURL: fileURL, options: options)
                if let placeholder = asset.placeholderForCreatedAsset {
                    PHAssetCollectionChangeRequest(for: album)?.addAssets([placeholder] as NSArray)
                }
            }
            return true
        } catch {
            return false
        }
    }
    func openSave(data: FlutterStandardTypedData, name: String) async -> Bool { false }
    func exist(name: String, saveMode: Int64) async -> Bool { false }
    func getPath(saveMode: Int64) async -> String? { nil }

    func deleteFiles(names: [String], saveMode: Int64) async throws -> Int64 {
        if permissionStatus() != true {
            guard await requestPermission() == true else { return 0 }
        }

        var wanted: [String: Set<String>] = [:]
        for name in names {
            let fileName = name.hasPrefix("sanity/") ? String(name.dropFirst("sanity/".count)) : name
            guard !fileName.isEmpty, !fileName.contains("/"), !fileName.contains(" ") else { continue }
            wanted[name.contains("sanity") ? "pxez_sanity" : "pxez", default: []].insert(fileName)
        }

        var assets: [PHAsset] = []
        var deleted = 0
        for (albumName, fileNames) in wanted {
            guard let album = Self.findAlbum(name: albumName) else { continue }
            var matched: Set<String> = []
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { asset, _, _ in
                guard let fileName = PHAssetResource.assetResources(for: asset).first?.originalFilename,
                      fileNames.contains(fileName) else { return }
                assets.append(asset)
                matched.insert(fileName)
            }
            deleted += matched.count
        }
        guard !assets.isEmpty else { return 0 }

        let targets = assets as NSArray
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(targets)
            }
        } catch {
            let cancelled = (error as NSError).domain == PHPhotosErrorDomain
                && (error as NSError).code == PHPhotosError.Code.userCancelled.rawValue
            throw PigeonError(
                code: cancelled ? "cancelled" : "delete_failed",
                message: error.localizedDescription,
                details: nil
            )
        }
        return Int64(deleted)
    }

    func choiceFolder(saveMode: Int64) async -> String? { nil }

    func permissionStatus() -> Bool? {
        if #available(iOS 14.0, macOS 11.0, *) {
            return PHPhotoLibrary.authorizationStatus(for: .readWrite) == .authorized
        }
        return PHPhotoLibrary.authorizationStatus() == .authorized
    }

    func requestPermission() async -> Bool? {
        if #available(iOS 14.0, macOS 11.0, *) {
            let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            return status == .authorized
        }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }
    
    static var picCacheDir: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("Pic", isDirectory: true)
    
    static func save(_ data: Data,name : String, in dir: String) {
        if PHPhotoLibrary.authorizationStatus() != PHAuthorizationStatus.authorized {
            PHPhotoLibrary.requestAuthorization({ (status) -> Void in
                if PHPhotoLibrary.authorizationStatus() != PHAuthorizationStatus.authorized {
                    return
                }
                createAlbum(albumName: dir, completion: { assetCollection in
                    self.save(data: data, name: name, assetCollection: assetCollection)
                })
            })
        } else {
            createAlbum(albumName: dir, completion: { assetCollection in
                self.save(data: data, name: name, assetCollection: assetCollection)
            })
        }
    }
    
    static func createAlbum(albumName: String, completion: @escaping (PHAssetCollection) -> Void) {
        if let assetCollection = self.findAlbum(name: albumName) {
            completion(assetCollection)
            return
        }
        PHPhotoLibrary.shared().performChanges({
            PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: albumName)
        }){ success, error in
            if success, let assetCollection = self.findAlbum(name: albumName) {
                completion(assetCollection)
            } else {
                
            }
        }
    }
    
    static func findAlbum(name: String) -> PHAssetCollection? {
        let fetchOptions = PHFetchOptions()
        fetchOptions.predicate = NSPredicate(format: "title = %@", name)
        let collection = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: fetchOptions)
        
        return collection.firstObject
    }
    
    static func save(data:Data,name:String, assetCollection: PHAssetCollection){
        if !FileManager.default.fileExists(atPath: picCacheDir.path) {
            do{
                try FileManager.default.createDirectory(at: picCacheDir, withIntermediateDirectories: true)
            } catch {
                print("create dir failed => \(picCacheDir.path)")
                return
            }
        }
        
        guard let fileName = name.split(separator: " ").last else { return }
        print("fileName = \(fileName)")
        
        let fileUrl = picCacheDir.appendingPathComponent("\(fileName)")
        
        do {
            try data.write(to: fileUrl)
            
        } catch {
            return
        }
        
        PHPhotoLibrary.shared().performChanges({
            guard let assetChangeRequest = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: fileUrl) else {
                return
            }
            let assetPlaceHolder = assetChangeRequest.placeholderForCreatedAsset
            let albumChangeRequest = PHAssetCollectionChangeRequest(for: assetCollection)
            let enumeration: NSArray = assetPlaceHolder == nil ? [] : [assetPlaceHolder!]
            albumChangeRequest?.addAssets(enumeration)
        }, completionHandler: { (success, error) -> Void in
            print("success \(success)")
            do {
                try FileManager.default.removeItem(at: fileUrl)
            } catch {
            }
        })
    }
}
