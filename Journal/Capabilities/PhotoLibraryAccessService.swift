import Photos

/// Photo Library permission helper for Journal.
enum PhotoLibraryAccessService {
    static func requestAccess() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }
}
