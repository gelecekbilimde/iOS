//
//  NotificationOnboardingView.swift
//  GelecekBilimdeApp
//

import SwiftUI

/// İlk açılışta gösterilen bildirim tercih ekranı.
struct NotificationOnboardingView: View {

    @ObservedObject var preferences: NotificationPreferences

    @State private var newVideos = true
    @State private var liveStreams = true
    @State private var isSaving = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "bell.badge")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            Text("Yayınlarımızı kaçırma")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text("Gelecek Bilimde YouTube kanalında yeni video olduğunda ya da Kick veya YouTube'da canlı yayına başladığımızda sana haber verelim mi? Tercihini istediğin zaman Hakkında sekmesinden değiştirebilirsin.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            VStack(spacing: 12) {
                Toggle("Yeni YouTube videoları", isOn: $newVideos)
                Divider()
                Toggle("Canlı yayınlar (Kick ve YouTube)", isOn: $liveStreams)
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
            )

            Spacer()

            Button {
                save(newVideos: newVideos, liveStreams: liveStreams)
            } label: {
                Text("Devam")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSaving)

            Button("Şimdi değil") {
                save(newVideos: false, liveStreams: false)
            }
            .disabled(isSaving)
        }
        .padding(24)
        .interactiveDismissDisabled()
    }

    private func save(newVideos: Bool, liveStreams: Bool) {
        isSaving = true
        Task {
            await preferences.completeOnboarding(newVideos: newVideos, liveStreams: liveStreams)
            isSaving = false
        }
    }
}

#Preview {
    NotificationOnboardingView(preferences: NotificationPreferences(defaults: UserDefaults(suiteName: "preview")!))
}
