//
//  DialerView.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import SwiftUI

struct DialerView: View {
    @State private var viewModel = DialerViewModel()
    @FocusState private var isNumberFieldFocused: Bool
    
    /// Sizes that adapt the dialer to the available window, so nothing is
    /// clipped on narrow/short canvases (iPad compatibility mode, small iPhones)
    /// while the iPhone layout stays exactly as designed.
    private struct Metrics {
        let logoHeight: CGFloat
        let fieldHeight: CGFloat
        let buttonSize: CGFloat
    }

    private func metrics(for size: CGSize) -> Metrics {
        let w = min(size.width, 430)
        let h = max(size.height, 1)
        let logoH = min(95, h * 0.12)
        let fieldH = min(100, h * 0.13)
        // Pad is 3.6×button wide (3 buttons + 2 gaps) plus 24pt padding each side,
        // and 5.8×button tall (5 rows + 4 gaps).
        let byWidth = (w - 48) / 3.6
        let byHeight = (h - logoH - fieldH - 88) / 5.8
        let button = max(44, min(80, byWidth, byHeight)) // 44 = min tap target
        return Metrics(logoHeight: logoH, fieldHeight: fieldH, buttonSize: button)
    }

    var body: some View {
        GeometryReader { geo in
            let m = metrics(for: geo.size)
            ScrollView {
                dialerContent(m)
                    // Cap the content width so the pad stays usable on wide
                    // windows (iPad compatibility mode), and centre it.
                    .frame(maxWidth: 430)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            // Safety net: only scrolls if the window is smaller than the
            // minimum tap-target layout. Never scrolls on iPhone.
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { AppBackgroundGradient() }
        .onTapGesture {
            isNumberFieldFocused = false
        }
        .alert(String(localized: "login.error.title"), isPresented: $viewModel.isShowingError) {
            if viewModel.isMicPermissionError {
                Button(String(localized: "contacts.permission.openSettings")) {
                    viewModel.clearError()
                    #if os(iOS)
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                    #endif
                }
            }
            Button(String(localized: "common.ok"), role: .cancel) {
                viewModel.clearError()
            }
        } message: {
            Text(viewModel.errorMessage ?? String(localized: "login.error.generic"))
        }
    }

    private func dialerContent(_ m: Metrics) -> some View {
        VStack(spacing: 0) {
            // Logo at the very top of the screen (no padding)
            Image("Logo")
                .resizable()
                .scaledToFit()
                .frame(height: m.logoHeight)
            
            // Account status below logo - shows username, tappable to toggle online/offline
            Button(action: {
                Task { await viewModel.toggleConnection() }
            }) {
                HStack(spacing: 6) {
                    if viewModel.isTogglingConnection {
                        ProgressView()
                            .controlSize(.mini)
                            .frame(width: 8, height: 8)
                    } else {
                        Circle()
                            .fill(viewModel.isRegistered ? Color.ippiGreen : Color.red)
                            .frame(width: 8, height: 8)
                    }
                    Text(viewModel.accountDisplay)
                        .font(.body)
                        .foregroundStyle(viewModel.isTogglingConnection ? .secondary
                            : viewModel.isRegistered ? Color.ippiGreen : .red)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.appBackground)
                .clipShape(Capsule())
                .shadow(color: .black.opacity(0.08), radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isTogglingConnection)
            .padding(.top, 6)
            
            // Registration error message with SIP error code
            if let errorMessage = viewModel.registrationError {
                VStack(spacing: 2) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                    if let errorDetails = viewModel.registrationErrorDetails {
                        Text(errorDetails)
                            .font(.caption2)
                            .foregroundStyle(.red.opacity(0.8))
                    }
                }
                .padding(.top, 4)
            }
            
            Spacer()
                .frame(maxHeight: 12)
            
            // Number display - clickable TextField for alphanumeric input
            // Disabled when offline to prevent input
            TextField(String(localized: "dialer.placeholder"), text: Binding(
                get: { viewModel.phoneNumber },
                set: { viewModel.setPhoneNumber($0) }
            ))
                .font(.system(size: m.fieldHeight * 0.36, weight: .light))
                .multilineTextAlignment(.center)
                .keyboardType(.default)
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
                .focused($isNumberFieldFocused)
                .padding(.horizontal, 32)
                .frame(height: m.fieldHeight)
                .disabled(!viewModel.isRegistered)
                .opacity(viewModel.isRegistered ? 1.0 : 0.5)
            
            Spacer()
                .frame(maxHeight: 12)
            
            // Dial pad with call button integrated
            // Disabled when offline
            DialPadView(
                phoneNumber: $viewModel.phoneNumber,
                onDigitTapped: { digit in
                    viewModel.appendDigit(digit)
                },
                onCall: {
                    Task { await viewModel.dial() }
                },
                onDelete: {
                    viewModel.deleteLastDigit()
                },
                canDial: viewModel.canDial,
                isLoading: viewModel.isLoading,
                showDelete: !viewModel.phoneNumber.isEmpty,
                isEnabled: viewModel.isRegistered,
                buttonSize: m.buttonSize
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }
}

#Preview {
    NavigationStack {
        DialerView()
    }
}
