import SwiftUI
import UIKit

struct CrisisHotline: Identifiable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let number: String

    var callURL: URL? { PhoneNumber.dialURL(for: number, allowShortCodes: true) }
}

struct CrisisHelpSheet: View {
    static let hotlines: [CrisisHotline] = [
        CrisisHotline(
            id: "988",
            title: "988 Suicide & Crisis Lifeline",
            subtitle: "Free, confidential 24/7 national crisis support",
            number: "988"
        ),
        CrisisHotline(
            id: "kernbhrs",
            title: "KernBHRS 24/7 Crisis & Access Line",
            subtitle: "Mental health crisis and substance use support — combined under BHSA",
            number: "1-800-991-5272"
        ),
        CrisisHotline(
            id: "911",
            title: "Emergency Services",
            subtitle: "Immediate danger or life-threatening emergency",
            number: "911"
        )
    ]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var unavailableCallNumber: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Help is a call away")
                            .font(.largeTitle.bold())
                        Text("If there is immediate danger or a life-threatening emergency, call 911.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 4)

                    ForEach(Self.hotlines) { hotline in
                        callCard(hotline)
                    }

                    Text("Kern Care Finder is an informational directory and is not a substitute for emergency medical care. Calls require phone service; the directory remains available offline.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.top, 4)
                }
                .padding(20)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Crisis Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Calling unavailable on this device", isPresented: Binding(
                get: { unavailableCallNumber != nil },
                set: { if !$0 { unavailableCallNumber = nil } }
            )) {
                if let number = unavailableCallNumber {
                    Button("Copy Number") { UIPasteboard.general.string = number }
                }
                Button("OK", role: .cancel) {}
            } message: {
                if let number = unavailableCallNumber {
                    Text("Dial \(number) from a phone.")
                }
            }
        }
        .tint(KernTheme.accentGreen)
    }

    private func callCard(_ hotline: CrisisHotline) -> some View {
        Button {
            guard let url = hotline.callURL else {
                unavailableCallNumber = hotline.number
                return
            }
            openURL(url) { accepted in
                if !accepted { unavailableCallNumber = hotline.number }
            }
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(hotline.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(hotline.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                    Text(hotline.number)
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(KernTheme.accentGreen)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "phone.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(KernTheme.greenFill, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(KernTheme.badgeBorder, lineWidth: 1)
            )
        }
        .buttonStyle(CrisisCardButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Call \(hotline.title), \(hotline.number)")
        .accessibilityHint(hotline.subtitle)
    }
}

private struct CrisisCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

#Preview { CrisisHelpSheet() }
