//
//  LoginView.swift
//  ippi Centrex Softphone
//
//  Created by ippi on 16/02/2026.
//

import SwiftUI

struct LoginView: View {
    @State private var viewModel = LoginViewModel()
    
    private var currentYear: String {
        String(Calendar.current.component(.year, from: Date()))
    }
    
    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    // Top spacing
                    Spacer()
                        .frame(height: geometry.size.height * 0.08)
                    
                    // Logo - 25% bigger (125 instead of 100)
                    VStack(spacing: 0) {
                        Image("Logo")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 125)
                        // Product name under the logo, in the logo's own blue
                        Text(verbatim: "Centrex")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(Color(hex: "005C91"))
                            .accessibilityAddTraits(.isHeader)
                    }
                    
                    Spacer()
                        .frame(height: geometry.size.height * 0.08)
                    
                    // Login form - iOS native grouped style
                    VStack(spacing: 16) {
                        // Username, password and domain fields grouped
                        VStack(spacing: 0) {
                            TextField(String(localized: "login.username.placeholder"), text: $viewModel.username)
                                .textContentType(.username)
                                .autocorrectionDisabled()
                                .scrollDismissesKeyboard(.interactively)
                                #if os(iOS)
                                .textInputAutocapitalization(.never)
                                .keyboardType(.asciiCapable)
                                #endif
                                .padding()
                            
                            Divider()
                                .padding(.leading, 16)
                            
                            SecureField(String(localized: "login.password.placeholder"), text: $viewModel.password)
                                .textContentType(.password)
                                .scrollDismissesKeyboard(.interactively)
                                .padding()

                            Divider()
                                .padding(.leading, 16)

                            HStack(spacing: 4) {
                                TextField(String(localized: "login.domain.placeholder"), text: $viewModel.domain)
                                    .autocorrectionDisabled()
                                    .scrollDismissesKeyboard(.interactively)
                                    #if os(iOS)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                                    #endif
                                Text(CentrexDomain.suffix)
                                    .foregroundStyle(.secondary)
                            }
                            .padding()
                        }
                        .background(Color.appSecondaryGroupedBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                        
                        // Login button
                        Button {
                            Task { await viewModel.login() }
                        } label: {
                            HStack {
                                Spacer()
                                if viewModel.isLoading {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("login.button")
                                        .fontWeight(.semibold)
                                }
                                Spacer()
                            }
                            .padding()
                            .background(viewModel.isFormValid || viewModel.isLoading ? Color.ippiBlue : Color(.systemGray4))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .allowsHitTesting(viewModel.isFormValid && !viewModel.isLoading)
                        .opacity(viewModel.isFormValid || viewModel.isLoading ? 1 : 0.6)
                        .padding(.top, 8)
                    }
                    .padding(.horizontal, 24)
                    
                    Spacer()
                    
                    // Footer - www.ippi.com above copyright, aligned to bottom
                    VStack(spacing: 4) {
                        // Links on one line, separated by a middle dot (usual login footer)
                        HStack(spacing: 6) {
                            // Verbatim: as a localized key, "www.ippi.com" is turned into a link in the system colour
                            Link(destination: URL(string: "https://www.ippi.com")!) {
                                Text(verbatim: "www.ippi.com")
                            }
                            Text(verbatim: "·").foregroundStyle(.secondary)
                            Link(String(localized: "common.privacyPolicy"), destination: Constants.App.privacyPolicyURL)
                        }
                        .foregroundStyle(Color.ippiBlue)
                        .tint(Color.ippiBlue)

                        // Copyright and version: same size, grey
                        Text(String(format: String(localized: "footer.copyright"), currentYear)
                             + " · Version \(Constants.App.versionLabel)")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)
                }
            }
            .background { AppBackgroundGradient() }
            .navigationTitle(String(localized: "login.title"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .alert(String(localized: "login.error.title"), isPresented: $viewModel.showError) {
            Button("OK") {
                viewModel.clearError()
            }
        } message: {
            Text(viewModel.errorMessage ?? String(localized: "login.error.generic"))
        }
    }
}

#Preview {
    LoginView()
}
