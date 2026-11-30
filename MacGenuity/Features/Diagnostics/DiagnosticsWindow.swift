//
//  DiagnosticsWindow.swift
//  MacGenuity
//
//  Tools for contributing new device profiles:
//    • Lists every HyperX-shaped HID interface with full fingerprint
//    • Live tail of structured logs (filterable by channel/level)
//    • Raw packet sender for probing undocumented commands
//

import SwiftUI
import AppKit

struct DiagnosticsWindow: View {
    @ObservedObject var viewModel: DeviceViewModel
    @ObservedObject var logger = FileLogger.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var rawHex: String = "50 00 00 00"
    @State private var sendKind: ProfilePacket.SendKind = .output
    @State private var receiveKind: ProfilePacket.ReceiveKind = .input
    private enum SendResult: Equatable {
        case idle, sending, sent, response(Data), failure(String)
    }
    @State private var sendResult: SendResult = .idle
    @State private var scanRequest = 0
    @State private var levelFilter: LogLevel = .debug
    @State private var channelFilter: LogChannel? = nil

    /// Cached candidate list. Discovery touches IOKit and logs each
    /// candidate, so we MUST NOT call it from the view body — every log
    /// line republishes `FileLogger.tail`, which would trigger another
    /// rebuild and another discovery, forever.
    @State private var candidates: [DiagnosticsCandidate] = []

    var body: some View {
        VSplitView {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    candidatesSection
                    rawSenderSection
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 280)

            logsSection
                .frame(minHeight: 200)
        }
        .frame(minWidth: 660, minHeight: 520)
        .background(DeviceTheme.background)
        .tint(DeviceTheme.controlTint)
        .task(id: scanRequest) {
            let devices = await viewModel.deviceService.diagnosticsCandidates()
            if !Task.isCancelled { candidates = devices }
        }
        .onChange(of: viewModel.availableDevices) { _ in scanRequest += 1 }
        .onChange(of: viewModel.activeProfile?.fingerprint) { _ in sendResult = .idle }
    }

    // MARK: - Candidates

    private var candidatesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("HID interfaces", systemImage: "cable.connector")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let active = viewModel.activeProfile {
                    Label(active.identifier, systemImage: "checkmark.seal")
                        .font(.caption.monospaced())
                        .foregroundStyle(DeviceTheme.caption)
                        .lineLimit(1)
                        .accessibilityLabel("Active profile \(active.identifier)")
                }
                Button {
                    scanRequest += 1
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .accessibilityLabel("Scan HID interfaces")
                .help("Scan HID interfaces")
            }
            if candidates.isEmpty {
                Text("No HyperX HID interfaces detected.")
                    .font(.callout)
                    .foregroundStyle(DeviceTheme.caption)
            } else {
                ForEach(candidates) { candidate in
                    candidateRow(candidate)
                }
            }
        }
        .padding(12)
        .devicePanel()
    }

    private func candidateRow(_ candidate: DiagnosticsCandidate) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(candidate.fingerprint.product.isEmpty ? String(localized: "(unnamed)") : candidate.fingerprint.product)
                    .font(.callout.weight(.medium))
                Spacer()
                if let resolved = candidate.resolvedProfile {
                    Text(resolved)
                        .font(.caption.monospaced())
                        .foregroundStyle(DeviceTheme.accent)
                } else {
                    Text("No profile").font(.caption).foregroundStyle(DeviceTheme.caption)
                }
            }
            Text(candidate.summary)
                .font(.caption.monospaced())
                .foregroundStyle(DeviceTheme.caption)
                .textSelection(.enabled)
        }
        .padding(9)
        .background(DeviceTheme.inset, in: RoundedRectangle(cornerRadius: 7))
    }

    // MARK: - Raw sender

    private var rawSenderSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Raw packet sender", systemImage: "terminal")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(viewModel.activeProfile?.fingerprint.product ?? String(localized: "Connect a supported mouse to send"))
                    .font(.caption)
                    .foregroundStyle(DeviceTheme.caption)
            }

            HStack(spacing: 12) {
                Picker("Send", selection: $sendKind) {
                    Text("Output").tag(ProfilePacket.SendKind.output)
                    Text("Feature").tag(ProfilePacket.SendKind.feature)
                }
                .pickerStyle(.segmented)
                .fixedSize()

                Picker("Receive", selection: $receiveKind) {
                    Text("Input").tag(ProfilePacket.ReceiveKind.input)
                    Text("Feature").tag(ProfilePacket.ReceiveKind.feature)
                    Text("None").tag(ProfilePacket.ReceiveKind.none)
                }
                .pickerStyle(.segmented)
                .fixedSize()
                Spacer()
            }

            HStack(spacing: 8) {
                Text("Hex packet").font(.callout).accessibilityHidden(true)
                TextField("Hex packet", text: $rawHex, prompt: Text("50 00 00 00"))
                    .textFieldStyle(.roundedBorder)
                    .font(.callout.monospaced())

                Button(sendResult == .sending ? "Sending…" : "Send") { Task { await sendRaw() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.activeProfile == nil || sendResult == .sending || rawHex.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            switch sendResult {
            case .idle, .sending:
                EmptyView()
            case .sent:
                Label("Packet sent", systemImage: "checkmark.circle")
                    .font(.callout).foregroundStyle(DeviceTheme.caption)
            case .failure(let err):
                Label(err, systemImage: "exclamationmark.circle")
                    .font(.callout)
                    .foregroundStyle(DeviceTheme.accent)
            case .response(let response):
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Response (\(response.count) bytes)")
                            .font(.system(size: 11, weight: .medium))
                        Spacer()
                        Button("Copy hex") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(response.hexString, forType: .string)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    Text(response.hexString)
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(DeviceTheme.inset, in: RoundedRectangle(cornerRadius: 7))
                }
            }
        }
        .padding(12)
        .devicePanel()
    }

    private func sendRaw() async {
        guard let target = viewModel.activeProfile?.fingerprint, sendResult != .sending else { return }
        guard var bytes = Data.parseHex(rawHex) else {
            sendResult = .failure(String(localized: "Could not parse hex. Use space- or comma-separated hex bytes."))
            return
        }
        guard bytes.count <= HIDTransport.packetSize else {
            sendResult = .failure(String(localized: "Packets can contain up to 64 bytes."))
            return
        }
        // Short commands are zero-padded; never silently truncate a command.
        if bytes.count < HIDTransport.packetSize {
            bytes.append(Data(count: HIDTransport.packetSize - bytes.count))
        }

        do {
            sendResult = .sending
            let response = try await viewModel.deviceService.sendRawPacket(
                bytes, to: target, sendKind: sendKind, receiveKind: receiveKind
            )
            guard target == viewModel.activeProfile?.fingerprint else { return }
            sendResult = response.map(SendResult.response) ?? .sent
        } catch {
            if target == viewModel.activeProfile?.fingerprint { sendResult = .failure(error.localizedDescription) }
        }
    }

    // MARK: - Logs

    private var logsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Live logs", systemImage: "list.bullet.rectangle")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()

                Button("Copy") {
                    let text = filteredEntries.map { format($0) }.joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .buttonStyle(.bordered)
                .help("Copy the filtered log")
                .disabled(filteredEntries.isEmpty)

                Button("Open log file") {
                    NSWorkspace.shared.activateFileViewerSelecting([logger.fileURL])
                }
                .buttonStyle(.bordered)

                Button("Clear") { logger.clearTail() }
                    .buttonStyle(.bordered)
                    .help("Clear the live log view")
            }

            HStack(spacing: 12) {
                Picker("Level", selection: $levelFilter) {
                    Text("Debug").tag(LogLevel.debug)
                    Text("Info").tag(LogLevel.info)
                    Text("Warn").tag(LogLevel.warning)
                    Text("Error").tag(LogLevel.error)
                }
                .fixedSize()

                Picker("Channel", selection: $channelFilter) {
                    Text("All").tag(LogChannel?.none)
                    Text("HID").tag(LogChannel?.some(.hid))
                    Text("Audio").tag(LogChannel?.some(.audio))
                    Text("Battery").tag(LogChannel?.some(.battery))
                    Text("Lighting").tag(LogChannel?.some(.lighting))
                    Text("App").tag(LogChannel?.some(.app))
                }
                .fixedSize()
            }
            .controlSize(.small)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if filteredEntries.isEmpty {
                            Text("No log entries match these filters.")
                                .font(.callout)
                                .foregroundStyle(DeviceTheme.caption)
                                .padding(8)
                        }
                        ForEach(filteredEntries) { entry in
                            Text(format(entry))
                                .font(.caption.monospaced())
                                .foregroundStyle(color(for: entry.level))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 1)
                                .id(entry.id)
                                .textSelection(.enabled)
                        }
                    }
                }
                .onChange(of: filteredEntries.last?.id) { newID in
                    guard let newID else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                        proxy.scrollTo(newID, anchor: .bottom)
                    }
                }
            }
            .background(DeviceTheme.inset, in: RoundedRectangle(cornerRadius: 7))
        }
        .padding(12)
        .devicePanel()
        .padding(12)
    }

    private var filteredEntries: [LogEntry] {
        logger.tail.filter { entry in
            entry.level >= levelFilter && (channelFilter == nil || channelFilter == entry.channel)
        }
    }

    private func format(_ entry: LogEntry) -> String {
        "\(Self.timestampFormatter.string(from: entry.date)) [\(entry.level.label)] [\(entry.channel.rawValue)] \(entry.message)"
    }

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    private func color(for level: LogLevel) -> Color {
        switch level {
        case .debug:   return DeviceTheme.caption
        case .info:    return .primary
        case .warning: return .orange
        case .error:   return DeviceTheme.accent
        }
    }
}
