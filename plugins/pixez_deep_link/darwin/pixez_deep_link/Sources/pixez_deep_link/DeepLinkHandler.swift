//
//  DeepLinkHandler.swift
//  Runner
//
//  Created by Perol Notsf on 2023/10/5.
//

import Foundation
#if os(iOS)
import Flutter
import UIKit
#elseif os(macOS)
import Cocoa
import FlutterMacOS
#endif

final class DeepLinkHandler: NSObject, FlutterStreamHandler, DeepLinkApi {
    var latestLink:String?
    var eventSink:FlutterEventSink?
    // Links that arrived while Dart was not listening (cold launch, engine
    // still starting, HelloPage not mounted yet). Handed out by
    // getInitialLink first, the rest flushed when the event stream opens.
    private var pendingLinks: [String] = []
    static let kEventsChannel = "deep_links/events";
    static let shared = DeepLinkHandler()
    #if os(iOS)
    private var connectionLink: String?
    #endif
    
    @objc static func register(with registrar: FlutterPluginRegistrar) {
        #if os(iOS)
        let messenger = registrar.messenger()
        registrar.addSceneDelegate(shared)
        #elseif os(macOS)
        let messenger = registrar.messenger
        #endif
        DeepLinkApiSetup.setUp(binaryMessenger: messenger, api: shared)
        let eventChannel = FlutterEventChannel(name: kEventsChannel, binaryMessenger: messenger)
        eventChannel.setStreamHandler(shared)
        registrar.addApplicationDelegate(shared)
    }

    func getInitialLink() -> String? {
        return pendingLinks.isEmpty ? nil : pendingLinks.removeFirst()
    }

    func getLatestLink() -> String? {
        return latestLink
    }
    
    #if os(iOS)
    @objc func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [AnyHashable : Any] = [:]) -> Bool {
        let url = launchOptions[UIApplication.LaunchOptionsKey.url] as? URL
        return deliver(url?.absoluteString)
    }
    
    @objc func application(_ application: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey : Any] = [:]) -> Bool {
        return deliver(url.absoluteString)
    }
    
    @objc func application(_ application: UIApplication, continue userActivity: NSUserActivity, restorationHandler: @escaping ([Any]) -> Void) -> Bool {
        return handle(userActivity: userActivity)
    }
    
    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions?
    ) -> Bool {
        guard let connectionOptions = connectionOptions else { return false }
        return handle(connectionOptions: connectionOptions)
    }
    
    /// Also called directly from SceneDelegate, since the plugin may be
    /// registered after the scene has already connected on cold launch.
    @discardableResult
    func handle(connectionOptions: UIScene.ConnectionOptions) -> Bool {
        var link = connectionOptions.urlContexts.first?.url.absoluteString
        if link == nil, let activity = connectionOptions.userActivities.first(where: { $0.activityType == NSUserActivityTypeBrowsingWeb }) {
            link = activity.webpageURL?.absoluteString
        }
        guard let link = link else { return false }
        if link == connectionLink { return true } // already delivered via the other path
        connectionLink = link
        return deliver(link)
    }
    
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
        return deliver(URLContexts.first?.url.absoluteString)
    }
    
    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) -> Bool {
        return handle(userActivity: userActivity)
    }

    private func handle(userActivity: NSUserActivity) -> Bool {
        guard userActivity.activityType == NSUserActivityTypeBrowsingWeb else {
            return false
        }
        return deliver(userActivity.webpageURL?.absoluteString)
    }
    #elseif os(macOS)
    func handleOpenURLs(_ urls: [URL]) -> Bool {
        for url in urls {
            deliver(url.absoluteString)
        }
        return !urls.isEmpty
    }
    #endif

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        let pending = pendingLinks
        pendingLinks = []
        if !pending.isEmpty {
            DispatchQueue.main.async { pending.forEach { events($0) } }
        }
        return nil
    }
    
    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }
    
    @discardableResult
    private func deliver(_ link: String?) -> Bool {
        guard let link = link else {
            return false
        }
        latestLink = link
        if let eventSink = eventSink {
            eventSink(link)
        } else {
            pendingLinks.append(link)
        }
        return true
    }
}

#if os(iOS)
extension DeepLinkHandler: FlutterPlugin, FlutterSceneLifeCycleDelegate {}
#elseif os(macOS)
extension DeepLinkHandler: FlutterAppLifecycleDelegate {}
#endif
