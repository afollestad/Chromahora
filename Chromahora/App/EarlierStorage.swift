//
//  EarlierStorage.swift
//  Chromahora
//

import Foundation

/// What versions before the App Group kept in the app's own container. Nothing reads or prunes it
/// now, though it still says where the device was.
enum EarlierStorage {
    static func delete(
        from defaults: UserDefaults = .standard,
        caches: URL = .cachesDirectory,
        sharedCaches: URL = AppGroup.cachesDirectory
    ) {
        // Without the group's entitlement the app's own container is still the one in use.
        guard caches != sharedCaches else {
            return
        }
        for name in ["SolarDays", "Forecast.json"] {
            try? FileManager.default.removeItem(at: caches.appending(path: name))
        }
        for key in ["lastDevicePlace", "lastDevicePlaceName"] {
            defaults.removeObject(forKey: key)
        }
    }
}
