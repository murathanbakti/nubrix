//
//  NubrixHelperProtocol.swift
//  NubrixHelper
//
//  Created by Alexander on 2025-11-16.
//

import Foundation

/// The protocol that this service will vend as its API. This protocol will also need to be visible to the process hosting the service.
@objc protocol NubrixHelperProtocol {
    func isAccessibilityAuthorized(with reply: @escaping (Bool) -> Void)
    func requestAccessibilityAuthorization()
    func ensureAccessibilityAuthorization(_ promptIfNeeded: Bool, with reply: @escaping (Bool) -> Void)
    // Keyboard backlight / CoreBrightness access (performed by the helper)
    func isKeyboardBrightnessAvailable(with reply: @escaping (Bool) -> Void)
    func currentKeyboardBrightness(with reply: @escaping (NSNumber?) -> Void)
    func setKeyboardBrightness(_ value: Float, with reply: @escaping (Bool) -> Void)
    // Screen brightness access (performed by the helper)
    func isScreenBrightnessAvailable(with reply: @escaping (Bool) -> Void)
    func currentScreenBrightness(with reply: @escaping (NSNumber?) -> Void)
    func setScreenBrightness(_ value: Float, with reply: @escaping (Bool) -> Void)
    func fetchClaudePlanUsage(with reply: @escaping (Data) -> Void)
    func fetchAntigravityPlanUsage(with reply: @escaping (Data) -> Void)
    func fetchSystemNotifications(after cursor: Int64, allowedApps: [String], with reply: @escaping (Data) -> Void)
    func fetchSystemNotificationApps(with reply: @escaping (Data) -> Void)
    // T3 Code runtime files and read-only token (the sandboxed app cannot read ~/.t3 or run its CLI)
    func fetchT3Server(with reply: @escaping (Data) -> Void)
    func issueT3Token(with reply: @escaping (Data) -> Void)
    // Bluetooth power (private IOBluetooth functions, performed by the helper)
    func bluetoothPowerState(with reply: @escaping (NSNumber?) -> Void)
    func setBluetoothPower(_ on: Bool, with reply: @escaping (Bool) -> Void)
}

/*
 To use the service from an application or other process, use NSXPCConnection to establish a connection to the service by doing something like this:

     connectionToService = NSXPCConnection(serviceName: "dev.nubrix.app.NubrixHelper")
     connectionToService.remoteObjectInterface = NSXPCInterface(with: (any NubrixHelperProtocol).self)
     connectionToService.resume()

 Once you have a connection to the service, you can use it like this:

     if let proxy = connectionToService.remoteObjectProxy as? NubrixHelperProtocol {
         proxy.performCalculation(firstNumber: 23, secondNumber: 19) { result in
             NSLog("Result of calculation is: \(result)")
         }
     }

 And, when you are finished with the service, clean up the connection like this:

     connectionToService.invalidate()
*/
