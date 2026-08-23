/*-------------------------------------------------------------------------------------------------------------------------
     File: StoreKit_Functions.swift
   Author: Kevin Messina
  Created: 7/21/26
 Modified: 08/23/2026 12:00 PM EDT
  Version: 1
   Source: CODEX: (GPT-5) 🤖AI Code a portion or all of this code.
 
©2026 Creative App Solutions, LLC. - All Rights Reserved.
--------------------------------------------------------------------------------------------------------------------------
NOTES:
-------------------------------------------------------------------------------------------------------------------------*/

import Foundation
import StoreKit

public actor AppEnvironment {
    public static let shared = AppEnvironment()

    /// Cached value in RAM (nil means it hasn't run yet)
    private var cachedIsTestFlight: Bool?

    /// Returns true if running in TestFlight (or a local device sandbox)
    public static func isTestFlight() async -> Bool {
        await shared.isTestFlight()
    }

    /// Returns true if running in TestFlight (or a local device sandbox)
    public func isTestFlight() async -> Bool {
        // 1. Return immediately if we already evaluated this during this app run
        if let cachedResult = cachedIsTestFlight {
            return cachedResult
        }

        do {
            // 2. Fetch the StoreKit 2 verification payload
            let verificationResult = try await AppTransaction.shared
            
            switch verificationResult {
            case .verified(let appTransaction):
                // 3. Evaluate and cache the state in RAM
                let result = appTransaction.environment == .sandbox
                cachedIsTestFlight = result
                return result
                
            case .unverified(_, _):
                cachedIsTestFlight = false
                return false
            }
        } catch {
            // Do not permanently cache errors, allowing a retry on network blips
            return false
        }
    }
}
