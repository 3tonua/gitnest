import AppKit
import SwiftUI

struct AboutView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
            Text("GitNest").font(.title.weight(.semibold))
            Text(AppRuntime.versionString).foregroundStyle(.secondary)
            Text(String(localized: "Find unfinished local Git work."))
            Link("github.com/3tonua/gitnest", destination: AppRuntime.githubURL)
            Text(String(localized: "Read-only. Ahead/behind uses local remote-tracking refs."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(width: 320)
    }
}
