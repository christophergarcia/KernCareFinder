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
            subtitle: "Mental health crisis and substance use support",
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Help is a call away")
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 8)
                    Text("If there is immediate danger or a life-threatening emergency, call 911.")
                        .padding(.bottom, 20)

                    ForEach(Self.hotlines) { hotline in
                        Divider()
                        callRow(hotline)
                    }

                    Divider()
                    Text("Kern Care Finder is an informational directory and is not a substitute for emergency medical care. Calls require phone service; the directory remains available offline.")
                        .font(.footnote)
                        .foregroundStyle(KernTheme.secondaryText)
                        .padding(.top, 16)
                }
                .frame(maxWidth: 540, alignment: .leading)
                .padding(20)
            }
            .navigationTitle("Crisis Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(KernTheme.interactiveTint)
    }

    private func callRow(_ hotline: CrisisHotline) -> some View {
        CallButton(name: hotline.title, number: hotline.number, url: hotline.callURL) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "phone.fill")
                        .font(.body)
                    Text(hotline.number)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .monospacedDigit()
                }
                .foregroundStyle(KernTheme.accentGreen)
                .padding(.bottom, 2)
                Text(hotline.title)
                    .font(.headline)
                Text(hotline.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(KernTheme.secondaryText)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hotline.subtitle)
    }
}

struct CallButton<Content: View>: View {
    let name: String
    let number: String
    let url: URL?
    @ViewBuilder let label: () -> Content
    @Environment(\.openURL) private var openURL
    @State private var unavailable = false

    var body: some View {
        Button {
            guard let url else {
                unavailable = true
                return
            }
            openURL(url) { accepted in
                if !accepted { unavailable = true }
            }
        } label: {
            label()
        }
        .accessibilityLabel("Call \(name), \(number)")
        .alert("Calling unavailable on this device", isPresented: $unavailable) {
            Button("Copy Number") { UIPasteboard.general.string = number }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Dial \(number) from a phone.")
        }
    }
}

#Preview { CrisisHelpSheet() }
