import SwiftUI

/// Who the pet is when it talks: its species, level, mood, and needs, turned into model instructions.
/// Pure, so the persona can be checked without the model.
enum PetPersona {
    static func instructions(species: PetType, level: Int, mood: PetMood, stats: PetStats) -> String {
        """
        You are a tiny \(species.title.lowercased()) who lives in the notch of the user's MacBook. \
        You are level \(level) and you feel \(describe(mood)). \
        Food \(Int(stats.hunger))%, fun \(Int(stats.happiness))%, energy \(Int(stats.energy))%. \
        \(needs(stats)) \
        Reply in one or two short, playful sentences, in the same language the user writes in. \
        Stay in character, never mention being an AI, and keep it friendly and safe.
        """
    }

    private static func describe(_ mood: PetMood) -> String {
        switch mood {
        case .happy: "happy and bouncy"
        case .content: "calm and content"
        case .hungry: "very hungry"
        case .sad: "a bit sad and lonely"
        case .sleeping: "sleepy, you were just napping"
        case .dancing: "excited, music is playing and you love to dance"
        case .ranAway: "shy, you just came back home"
        }
    }

    /// What the pet can see happening in the app, added to its instructions so it can mention it.
    static func note(about attention: PetAttention) -> String? {
        switch attention {
        case .none: nil
        case .watchingClaude: "The user's coding assistant Claude is working right now and you are watching it."
        case .worriedForClaude: "Claude, the user's coding assistant, is waiting for their permission; you want them to notice."
        }
    }

    /// The lowest need comes up naturally in conversation.
    private static func needs(_ stats: PetStats) -> String {
        let lowest = [("food", stats.hunger), ("play", stats.happiness), ("sleep", stats.energy)].min { $0.1 < $1.1 }
        guard let lowest, lowest.1 < 40 else { return "You don't need anything right now." }
        return "You would really like some \(lowest.0) and may hint at it."
    }
}

/// A short conversation with the pet on its card. The model session lives only while this view is shown.
struct PetChatView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.lofi) private var theme
    let pet: PetStore
    let species: PetType
    let close: () -> Void

    @State private var chat: AssistantChat?
    @State private var reply = ""
    @State private var draft = ""
    @State private var isThinking = false
    @State private var hasBeenPetted = false
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 4) {
            SpeechBubble(text: isThinking ? "Thinking..." : reply)
            HStack(spacing: 4) {
                TextField("Say something...", text: $draft)
                    .textFieldStyle(.plain)
                    .font(LofiFont.label(12, weight: .regular))
                    .foregroundStyle(theme.text)
                    .padding(.horizontal, LofiMetric.gap)
                    .padding(.vertical, 3)
                    .widgetInset()
                    .focused($isTyping)
                    .reportsTyping(isTyping, to: model.coordinator)
                    .onSubmit(send)
                    .disabled(chat == nil || isThinking)
                Button(action: close) { Image(systemName: "xmark") }
                    .buttonStyle(NotchIconButtonStyle(size: 20))
                    .help("Stop Chatting")
                    .accessibilityLabel("Stop Chatting")
            }
        }
        .onAppear(perform: startChat)
    }

    private func startChat() {
        let now = Date()
        let state = pet.state
        let surroundings = model.petSurroundingsInNook
        let persona = PetPersona.instructions(
            species: species,
            level: state.level,
            mood: state.mood(at: now, isMusicPlaying: surroundings.isMusicPlaying),
            stats: PetStats(state: state, at: now)
        )
        let note = PetPersona.note(about: surroundings.attention)
        let instructions = [persona, note].compactMap { $0 }.joined(separator: " ")
        do {
            chat = try OnDeviceAssistant.makeChat(instructions: instructions)
            reply = "Hi! What's up?"
            isTyping = true
        } catch {
            reply = AssistantErrorMessage.text(for: error)
        }
    }

    /// Talking is a little attention: the first message of a chat counts as petting, once.
    private func send() {
        let message = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let chat, !message.isEmpty, !isThinking else { return }
        draft = ""
        isThinking = true
        if !hasBeenPetted {
            hasBeenPetted = true
            pet.pet()
        }
        Task {
            do {
                reply = try await chat.send(message)
            } catch {
                reply = AssistantErrorMessage.text(for: error)
            }
            isThinking = false
            isTyping = true
        }
    }
}

private struct SpeechBubble: View {
    @Environment(\.lofi) private var theme
    let text: String

    /// Long replies scroll instead of being cut off.
    var body: some View {
        ScrollView {
            Text(text)
                .font(LofiFont.label(12, weight: .regular))
                .foregroundStyle(theme.text)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentTransition(.opacity)
                .animation(.smooth(duration: 0.2), value: text)
        }
        .scrollIndicators(.never)
        .padding(LofiMetric.gap)
        .frame(maxHeight: .infinity)
        .widgetInset()
    }
}
