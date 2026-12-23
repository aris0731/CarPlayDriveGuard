import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject private var state = AppState.shared
    @Environment(\.dismiss) private var dismiss
    @State private var npaStatus: String = ""
    @State private var tdxStatus: String = ""
    @State private var isSyncingNPA = false
    @State private var isSyncingTDX = false
    @State private var showAudioImporter = false
    @State private var pendingImportSlot: VoiceAudioCueSlot? = nil
    @State private var customPackStatus: String = ""
    @State private var customPackRevision: Int = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("全台警政署測速照相開放資料（免 API Key）") {
                    Button {
                        Task { await syncNPACameras() }
                    } label: {
                        HStack {
                            Label(
                                isSyncingNPA ? "下載解析全台 CSV 中..." : "同步全台測速照相（data.gov.tw #7320）",
                                systemImage: "camera.metering.spot"
                            )
                            Spacer()
                            if isSyncingNPA { ProgressView() }
                        }
                    }
                    .disabled(isSyncingNPA)

                    if state.npaCameraCount > 0 {
                        Text("已載入警政署全台測速點：\(state.npaCameraCount) 筆（支援離線快取）")
                            .font(.footnote)
                            .foregroundStyle(.green)
                    }
                    if !npaStatus.isEmpty {
                        Text(npaStatus)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("台灣 TDX 全台國道／市區路況、充電站與停車場") {
                    Picker("同步縣市", selection: $state.selectedCity) {
                        ForEach(TaiwanCity.allCases) { city in
                            Text(city.displayName).tag(city)
                        }
                    }

                    TextField("TDX Client ID", text: $state.tdxClientId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("TDX Client Secret", text: $state.tdxClientSecret)

                    Button {
                        Task { await syncTDXAll() }
                    } label: {
                        HStack {
                            Label(
                                isSyncingTDX ? "同步 TDX 全台資料中..." : "一鍵同步國道/市區路況 + 充電站 + 停車場",
                                systemImage: "arrow.triangle.2.circlepath"
                            )
                            Spacer()
                            if isSyncingTDX { ProgressView() }
                        }
                    }
                    .disabled(isSyncingTDX || state.tdxClientId.isEmpty || state.tdxClientSecret.isEmpty)

                    if !tdxStatus.isEmpty {
                        Text(tdxStatus)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("青鳥地圖外觀與導航車標") {
                    Picker("導航車標圖示", selection: $state.vehicleIconStyle) {
                        ForEach(VehicleIconStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                }

                Section("導航路線偏好與智慧避塞") {
                    Toggle("避開高速公路（國道）", isOn: $state.avoidHighways)
                    Toggle("避開收費道路", isOn: $state.avoidTolls)
                    Toggle("偏離路線自動重新規劃（Auto-Reroute）", isOn: $state.autoRerouteEnabled)
                    Toggle("途中每 3 分鐘自動偵測更省時避塞路線", isOn: $state.dynamicTrafficCheckEnabled)
                }

                Section("導航聲音播放方式（比照 Google / 高德導航）") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("播報模式")
                            .font(.subheadline.weight(.medium))
                        Picker("播報模式", selection: $state.guidanceVerbosityMode) {
                            ForEach(GuidanceVerbosityMode.allCases) { mode in
                                Text(mode.shortTitle).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        Text(state.guidanceVerbosityMode.displayName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("導航語音音量")
                            .font(.subheadline.weight(.medium))
                        Picker("導航語音音量", selection: $state.guidanceVolumePreset) {
                            ForEach(GuidanceVolumePreset.allCases) { vol in
                                Text(vol.shortTitle).tag(vol)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    Picker("音訊輸出通道", selection: $state.audioOutputRouteMode) {
                        ForEach(AudioOutputRouteMode.allCases) { route in
                            Text(route.displayName).tag(route)
                        }
                    }
                    .onChange(of: state.audioOutputRouteMode) { _, _ in
                        SpeedAlertEngine.shared.applyCurrentAudioSessionConfiguration()
                    }
                    Text(state.audioOutputRouteMode.hintDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Picker("背景音樂混音方式", selection: $state.audioMixingMode) {
                        ForEach(AudioMixingMode.allCases) { mix in
                            Text(mix.displayName).tag(mix)
                        }
                    }
                    .onChange(of: state.audioMixingMode) { _, _ in
                        SpeedAlertEngine.shared.applyCurrentAudioSessionConfiguration()
                    }

                    Toggle("測速與臨近轉彎前播放叮咚提示音", isOn: $state.chimeBeforeAlert)
                    Toggle("通話中自動靜音不打斷電話", isOn: $state.muteDuringPhoneCall)
                    Toggle("路口轉彎三段式語音預報（500 / 200 / 50m）", isOn: $state.turnVoiceAlertsEnabled)
                }

                Section("導航語音角色包（高德風／自訂原聲 MP3／卡通台詞）") {
                    Picker("語音角色模式", selection: $state.voicePackStyle) {
                        ForEach(VoicePackStyle.allCases) { pack in
                            Text(pack.displayName).tag(pack)
                        }
                    }
                    .onChange(of: state.voicePackStyle) { _, _ in
                        SpeedAlertEngine.shared.stopSpeaking()
                    }
                    Text(state.voicePackStyle.shortDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button {
                        if state.isVoicePreviewPlaying {
                            SpeedAlertEngine.shared.stopSpeaking()
                        } else {
                            SpeedAlertEngine.shared.previewVoicePack(state.voicePackStyle)
                        }
                    } label: {
                        Label(
                            state.isVoicePreviewPlaying ? "停止試聽" : "試聽目前聲音與通道（\(state.voicePackStyle.displayName)）",
                            systemImage: state.isVoicePreviewPlaying ? "stop.circle.fill" : "speaker.wave.2.fill"
                        )
                        .foregroundStyle(state.isVoicePreviewPlaying ? .red : .accentColor)
                    }

                    // Real Custom Audio Pack Importer (MP3 / M4A / WAV) for authentic character voices (e.g. real Shin-chan clips)
                    DisclosureGroup("匯入真實角色原聲語音包（MP3 / M4A / WAV · 已載入 \(CustomVoicePackManager.shared.importedCount) 項）") {
                        Text("因系統內建語音僅能調整音調與台詞，無法直接變成原版動畫配音員原聲。若您有自行準備的小新／卡通／真人 MP3 或 M4A 音檔，可從 iPhone「檔案」App 匯入，系統會直接播放原聲並支援 CarPlay 與音樂壓低。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Button {
                            pendingImportSlot = nil
                            showAudioImporter = true
                        } label: {
                            Label("一鍵批次匯入多個音檔（依檔名自動對應）", systemImage: "folder.badge.plus")
                        }

                        ForEach(VoiceAudioCueSlot.allCases) { slot in
                            let hasFile = CustomVoicePackManager.shared.audioURL(for: slot) != nil
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(slot.displayName)
                                        .font(.subheadline)
                                    Text(hasFile ? "✅ 已匯入真實音檔" : "未設定（將自動以系統語音補播）")
                                        .font(.caption2)
                                        .foregroundStyle(hasFile ? .green : .secondary)
                                }
                                Spacer()
                                if hasFile {
                                    Button {
                                        SpeedAlertEngine.shared.previewCustomCueSlot(slot)
                                    } label: {
                                        Image(systemName: "play.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                    .buttonStyle(.borderless)
                                }
                                Button(hasFile ? "更換" : "選檔") {
                                    pendingImportSlot = slot
                                    showAudioImporter = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                            }
                            .id("\(slot.rawValue)-\(customPackRevision)")
                        }

                        if CustomVoicePackManager.shared.importedCount > 0 {
                            Button("清除全部自訂音檔", role: .destructive) {
                                SpeedAlertEngine.shared.stopSpeaking()
                                CustomVoicePackManager.shared.clearAll()
                                customPackRevision += 1
                                customPackStatus = "已清除全部自訂語音檔。"
                            }
                        }

                        if !customPackStatus.isEmpty {
                            Text(customPackStatus)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    VStack(alignment: .leading) {
                        Text("測速提前預警距離：\(Int(state.alertDistanceMeters)) 公尺")
                        Slider(value: $state.alertDistanceMeters, in: 200...800, step: 50)
                    }
                }

                Section("地圖顯示圖層") {
                    ForEach(POICategory.allCases) { cat in
                        Toggle(cat.displayName, isOn: Binding(
                            get: { state.enabledCategories.contains(cat) },
                            set: { _ in state.toggleCategory(cat) }
                        ))
                    }
                }
            }
            .navigationTitle("資料來源與行車設定")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        SpeedAlertEngine.shared.stopSpeaking()
                        dismiss()
                    }
                }
            }
            .onDisappear {
                SpeedAlertEngine.shared.stopSpeaking()
            }
            .fileImporter(
                isPresented: $showAudioImporter,
                allowedContentTypes: [.audio],
                allowsMultipleSelection: pendingImportSlot == nil
            ) { result in
                handleAudioImportResult(result)
            }
        }
    }

    private func handleAudioImportResult(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard !urls.isEmpty else { return }
            if let slot = pendingImportSlot, let first = urls.first {
                do {
                    _ = try CustomVoicePackManager.shared.importAudio(from: first, into: slot)
                    state.voicePackStyle = .customAudio
                    customPackRevision += 1
                    customPackStatus = "已匯入「\(slot.displayName)」原聲檔，並自動切換為自訂原聲語音包！"
                } catch {
                    customPackStatus = "匯入失敗：\(error.localizedDescription)"
                }
            } else {
                let outcome = CustomVoicePackManager.shared.batchImport(urls: urls)
                if outcome.imported > 0 {
                    state.voicePackStyle = .customAudio
                }
                customPackRevision += 1
                if outcome.unmatched.isEmpty {
                    customPackStatus = "批次匯入成功：共載入 \(outcome.imported) 個原聲檔！"
                } else {
                    customPackStatus = "已匯入 \(outcome.imported) 個；未辨識檔名（請改用逐項選檔）：\(outcome.unmatched.joined(separator: "、"))"
                }
            }
        case .failure(let err):
            customPackStatus = "選檔取消或失敗：\(err.localizedDescription)"
        }
    }

    private func syncNPACameras() async {
        isSyncingNPA = true
        defer { isSyncingNPA = false }
        do {
            let cameras = try await NPASpeedCameraService.shared.fetchTaiwanSpeedCameras()
            state.replacePOIs(for: .speedCamera, with: cameras)
            state.npaCameraCount = cameras.count
            state.lastSyncDescription = "警政署全台測速 \(cameras.count) 筆"
            state.publishWidgetSnapshot()
            npaStatus = "同步完成：已載入全台 \(cameras.count) 支真實測速照相！"
        } catch {
            npaStatus = "同步失敗：\(error.localizedDescription)"
        }
    }

    private func syncTDXAll() async {
        isSyncingTDX = true
        defer { isSyncingTDX = false }
        do {
            let summary = try await TDXService.shared.syncAll(
                city: state.selectedCity,
                clientId: state.tdxClientId,
                clientSecret: state.tdxClientSecret
            )
            if !summary.trafficIncidents.isEmpty {
                state.replacePOIs(for: .trafficIncident, with: summary.trafficIncidents)
            }
            if !summary.evStations.isEmpty {
                state.replacePOIs(for: .evCharging, with: summary.evStations)
            }
            if !summary.parkingLots.isEmpty {
                state.replacePOIs(for: .parking, with: summary.parkingLots)
            }
            state.tdxTrafficCount = summary.trafficIncidents.count
            state.tdxEVCount = summary.evStations.count
            state.lastSyncDescription = "TDX \(state.selectedCity.displayName) + 國道同步完成"
            state.publishWidgetSnapshot()
            tdxStatus = "同步成功：國道/市區路況 \(summary.trafficIncidents.count) 筆 · 充電站 \(summary.evStations.count) 筆 · 停車場 \(summary.parkingLots.count) 筆"
        } catch {
            tdxStatus = "TDX 同步失敗：\(error.localizedDescription)"
        }
    }
}
