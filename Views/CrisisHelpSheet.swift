import SwiftUI

struct CrisisHelpSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Help is a call away").font(.largeTitle.bold())
                    Text("If there is immediate danger or a life-threatening emergency, call 911.")
                    call("988 Suicide & Crisis Lifeline", number: "988", dial: "988?oai_link_source=model_response_hotline")
                    call("KernBHRS 24/7 Mental Health Crisis Hotline", number: "1-800-991-5272", dial: "18009915272")
                    call("KernBHRS Substance Use Access Line", number: "1-866-266-4898", dial: "18662664898")
                    call("Emergency Services", number: "911", dial: "911")
                    Text("Kern Care Finder is an informational directory and is not a substitute for emergency medical care. Calls require phone service; the directory remains available offline.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(24)
            }.navigationTitle("Crisis Help").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.tint(.red)
    }
    private func call(_ title: String, number: String, dial: String) -> some View {
        Button { if let url = URL(string: "tel:" + dial) { openURL(url) } } label: {
            HStack {
                VStack(alignment: .leading, spacing: 6) { Text(title).font(.headline); Text(number).font(.title3.bold()) }
                Spacer(); Image(systemName: "phone.fill")
            }.frame(maxWidth: .infinity, minHeight: 60).padding(10)
        }.buttonStyle(.borderedProminent).accessibilityLabel("Call \(title), \(number)")
    }
}

#Preview { CrisisHelpSheet() }
