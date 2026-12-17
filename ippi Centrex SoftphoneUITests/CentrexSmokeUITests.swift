//
//  CentrexSmokeUITests.swift
//  ippi Centrex SoftphoneUITests
//

import XCTest

/// Logs in with a real centrex test account and captures the Settings and
/// Contacts screens. Read-only: it saves nothing. Run by hand with the credentials passed as
/// TEST_RUNNER_CENTREX_DOMAIN, TEST_RUNNER_CENTREX_USER and TEST_RUNNER_CENTREX_PASSWORD
/// (xcodebuild forwards TEST_RUNNER_* to the test runner); skipped otherwise. The platform follows
/// the build configuration: a Debug run needs a recette account (a domain of the recette platform, see Secrets.swift).
final class CentrexSmokeUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLoginThenSettingsAndContacts() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let domain = environment["CENTREX_DOMAIN"],
              let username = environment["CENTREX_USER"],
              let password = environment["CENTREX_PASSWORD"] else {
            throw XCTSkip("Set TEST_RUNNER_CENTREX_DOMAIN, _USER and _PASSWORD to run this test")
        }

        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", "(fr)",
            "-AppleLocale", "fr_FR",
        ]
        app.launch()

        // Login, unless a session was restored
        let loginButton = app.buttons["Se connecter"]
        if loginButton.waitForExistence(timeout: 10) {
            // Order on screen: username, password, domain
            let usernameField = app.textFields.element(boundBy: 0)
            usernameField.tap()
            usernameField.typeText(username)
            let passwordField = app.secureTextFields.element(boundBy: 0)
            passwordField.tap()
            passwordField.typeText(password)
            let domainField = app.textFields.element(boundBy: 1)
            domainField.tap()
            domainField.typeText(domain)
            loginButton.tap()
        }

        // Onboarding after a fresh login: system prompts (permissions, "save password") can
        // cover it and swallow a tap, so dismiss them and tap again until the tabs show
        let continueButton = app.buttons["Continuer"]
        let settingsTab = app.tabBars.buttons["Réglages"]
        if continueButton.waitForExistence(timeout: 40) {
            for _ in 0..<4 where !settingsTab.exists {
                acceptSystemAlerts()
                dismissSavePasswordPrompt(app)
                if continueButton.exists {
                    continueButton.tap()
                }
                _ = settingsTab.waitForExistence(timeout: 5)
            }
        }
        XCTAssertTrue(settingsTab.waitForExistence(timeout: 20), "Not logged in")

        settingsTab.tap()
        // A row of the Centrex section (headers may be shown in capitals)
        XCTAssertTrue(app.staticTexts["Langue des annonces"].waitForExistence(timeout: 20))
        sleep(3)
        capture("1-reglages", app)

        let contactsTab = app.tabBars.buttons["Contacts"]
        contactsTab.tap()
        // Section header, shown in capitals on recent iOS versions
        let myCardHeader = app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Ma fiche")).firstMatch
        XCTAssertTrue(myCardHeader.waitForExistence(timeout: 20))
        capture("2-contacts-entreprise", app)

        // "Ma fiche" row: the only one showing "Poste <extension>"
        let myCard = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Poste '")).firstMatch
        XCTAssertTrue(myCard.waitForExistence(timeout: 5))
        myCard.tap()
        sleep(2)
        capture("3-ma-fiche", app)

        let editButton = app.buttons["Modifier"]
        if editButton.waitForExistence(timeout: 5) {
            editButton.tap()
            sleep(2)
            capture("4-ma-fiche-modifier", app)
            app.buttons["Annuler"].tap()
        }

        // Voicemail tab: list only (playing would mark messages listened)
        app.tabBars.buttons["Messagerie"].tap()
        sleep(3)
        capture("5-messagerie", app)

        // Recents › All calls
        app.tabBars.buttons["Récents"].tap()
        app.buttons["Tous les appels"].tap()
        sleep(3)
        capture("6-tous-les-appels", app)
    }

    /// Microphone and contacts permission alerts belong to SpringBoard
    @MainActor
    private func acceptSystemAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<6 {
            // iOS 18 contacts access is a sheet ("Partager les N contacts"), not an alert
            let shareAll = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Partager les'")).firstMatch
            if shareAll.exists {
                shareAll.tap()
                continue
            }
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 2) else { return }
            let allow = alert.buttons.allElementsBoundByIndex.first { button in
                ["Autoriser", "OK", "Allow", "Continuer"].contains { button.label.hasPrefix($0) }
            }
            (allow ?? alert.buttons.element(boundBy: alert.buttons.count - 1)).tap()
        }
    }

    /// iOS offers to save the password after login on a signed build
    @MainActor
    private func dismissSavePasswordPrompt(_ app: XCUIApplication) {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for candidate in [app.buttons["Plus tard"], springboard.buttons["Plus tard"], app.buttons["Not Now"], springboard.buttons["Not Now"]]
        where candidate.waitForExistence(timeout: 1) {
            candidate.tap()
            return
        }
    }

    @MainActor
    private func capture(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
