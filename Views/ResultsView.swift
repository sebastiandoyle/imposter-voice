import SwiftUI

struct ResultsView: View {
    @EnvironmentObject var agoraManager: AgoraManager
    let onNextRound: () -> Void
    let onReturnToLobby: () -> Void

    @State private var showReveal = true

    // Design colors
    private let backgroundColor = Color(hex: "0F0F23")
    private let primaryColor = Color(hex: "6366F1")
    private let imposterRed = Color(hex: "EF4444")
    private let successGreen = Color(hex: "22C55E")

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            // Reveal overlay
            if showReveal {
                revealOverlay
                    .transition(.opacity)
                    .zIndex(100)
            }

            // Results content
            if !showReveal {
                resultsContent
                    .transition(.opacity)
            }
        }
        .onAppear {
            // Auto-dismiss reveal after 2.5 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                withAnimation(.easeInOut(duration: 0.5)) {
                    showReveal = false
                }
            }
        }
    }

    // MARK: - Reveal Overlay

    @ViewBuilder
    private var revealOverlay: some View {
        if let roomState = agoraManager.roomState,
           let imposterPlayer = roomState.players.first(where: { $0.id == roomState.imposterUserId }) {

            let imposterCaught = calculateImposterCaught()

            Color.black.opacity(0.9)
                .ignoresSafeArea()

            VStack(spacing: 20) {
                Text("THE IMPOSTER WAS")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(3)

                AnimatedFace(
                    faceColor: imposterPlayer.faceColor,
                    expressionState: ExpressionState(),
                    isSpeaking: false,
                    size: 120
                )

                Text(imposterPlayer.name)
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundColor(.white)

                Text(imposterCaught ? "CAUGHT!" : "ESCAPED!")
                    .font(.system(size: 24, weight: .black, design: .rounded))
                    .foregroundColor(imposterCaught ? successGreen : imposterRed)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        Capsule()
                            .fill(imposterCaught ? successGreen.opacity(0.2) : imposterRed.opacity(0.2))
                            .overlay(
                                Capsule()
                                    .stroke(imposterCaught ? successGreen.opacity(0.5) : imposterRed.opacity(0.5), lineWidth: 1)
                            )
                    )
            }
        }
    }

    // MARK: - Results Content

    @ViewBuilder
    private var resultsContent: some View {
        if let roomState = agoraManager.roomState {
            let imposterCaught = calculateImposterCaught()
            let imposterPlayer = roomState.players.first(where: { $0.id == roomState.imposterUserId })
            let isHost = roomState.isHost

            ScrollView {
                VStack(spacing: 20) {
                    // Header
                    VStack(spacing: 4) {
                        Text("Round \(roomState.roundNumber) Results")
                            .font(.system(size: 24, weight: .black, design: .rounded))
                            .foregroundColor(.white)

                        if let imposterName = imposterPlayer?.name {
                            Text(imposterCaught ? "\(imposterName) was caught!" : "\(imposterName) escaped!")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(imposterCaught ? successGreen : imposterRed)
                        }
                    }
                    .padding(.top, 20)

                    // Imposter reveal card
                    if let imposterPlayer = imposterPlayer {
                        imposterCard(player: imposterPlayer, caught: imposterCaught)
                    }

                    // Vote breakdown
                    voteBreakdown

                    // Scoreboard
                    scoreboard

                    // Action buttons
                    VStack(spacing: 12) {
                        if isHost {
                            Button(action: onNextRound) {
                                Text("Next Round")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                    .background(primaryColor)
                                    .cornerRadius(12)
                            }

                            Button(action: onReturnToLobby) {
                                Text("Return to Lobby")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white.opacity(0.6))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(Color.white.opacity(0.1))
                                    .cornerRadius(12)
                            }
                        } else {
                            Text("Waiting for host to start next round...")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.white.opacity(0.4))
                        }
                    }
                    .padding(.top, 10)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
        }
    }

    // MARK: - Imposter Card

    @ViewBuilder
    private func imposterCard(player: RemotePlayer, caught: Bool) -> some View {
        HStack(spacing: 16) {
            AnimatedFace(
                faceColor: player.faceColor,
                expressionState: ExpressionState(),
                isSpeaking: false,
                size: 60
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("THE IMPOSTER")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(2)

                Text(player.name)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
            }

            Spacer()

            Text(caught ? "Caught" : "+2 pts")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(caught ? successGreen : imposterRed)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(caught ? successGreen.opacity(0.2) : imposterRed.opacity(0.2))
                )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.05))
        )
    }

    // MARK: - Vote Breakdown

    @ViewBuilder
    private var voteBreakdown: some View {
        if let roomState = agoraManager.roomState {
            VStack(alignment: .leading, spacing: 12) {
                Text("VOTE BREAKDOWN")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(2)

                ForEach(roomState.players, id: \.id) { player in
                    let votesReceived = countVotesFor(playerId: player.id)
                    let isImposter = player.id == roomState.imposterUserId
                    let votersNames = getVotersFor(playerId: player.id)

                    HStack(spacing: 12) {
                        AnimatedFace(
                            faceColor: player.faceColor,
                            expressionState: ExpressionState(),
                            isSpeaking: false,
                            size: 40
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(player.name)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white)

                                if isImposter {
                                    Text("IMPOSTER")
                                        .font(.system(size: 8, weight: .black))
                                        .foregroundColor(imposterRed)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(imposterRed.opacity(0.2))
                                        .cornerRadius(4)
                                }
                            }

                            if !votersNames.isEmpty {
                                Text("Voted by: \(votersNames.joined(separator: ", "))")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(.white.opacity(0.4))
                            }
                        }

                        Spacer()

                        Text("\(votesReceived) vote\(votesReceived == 1 ? "" : "s")")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white.opacity(0.6))
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isImposter ? imposterRed.opacity(0.1) : Color.white.opacity(0.05))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isImposter ? imposterRed.opacity(0.3) : Color.clear, lineWidth: 1)
                            )
                    )
                }
            }
        }
    }

    // MARK: - Scoreboard

    @ViewBuilder
    private var scoreboard: some View {
        if let roomState = agoraManager.roomState {
            let sortedPlayers = roomState.players.sorted { a, b in
                let scoreA = roomState.playerScores[a.id] ?? 0
                let scoreB = roomState.playerScores[b.id] ?? 0
                return scoreA > scoreB
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("SCOREBOARD")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white.opacity(0.6))
                    .tracking(2)

                ForEach(Array(sortedPlayers.enumerated()), id: \.element.id) { index, player in
                    let score = roomState.playerScores[player.id] ?? 0
                    let roundScore = calculateRoundScore(for: player.id)
                    let isLocal = player.id == roomState.localUserId

                    HStack(spacing: 12) {
                        // Rank badge
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .black))
                            .foregroundColor(index == 0 ? .black : (index < 3 ? .black : .white))
                            .frame(width: 24, height: 24)
                            .background(
                                Circle()
                                    .fill(rankColor(for: index))
                            )

                        AnimatedFace(
                            faceColor: player.faceColor,
                            expressionState: ExpressionState(),
                            isSpeaking: false,
                            size: 40
                        )

                        HStack(spacing: 4) {
                            Text(player.name)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(.white)

                            if isLocal {
                                Text("YOU")
                                    .font(.system(size: 8, weight: .black))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 2)
                                    .background(successGreen)
                                    .cornerRadius(4)
                            }
                        }

                        Spacer()

                        HStack(spacing: 4) {
                            Text("\(score)")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white)

                            if roundScore > 0 {
                                Text("+\(roundScore)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(successGreen)
                            }
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(isLocal ? successGreen.opacity(0.1) : Color.white.opacity(0.05))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isLocal ? successGreen.opacity(0.3) : Color.clear, lineWidth: 1)
                            )
                    )
                }
            }
        }
    }

    // MARK: - Helper Functions

    private func calculateImposterCaught() -> Bool {
        guard let roomState = agoraManager.roomState else { return false }

        // Count votes for each player
        var voteCounts: [UInt: Int] = [:]
        for targetId in roomState.votes.values {
            voteCounts[targetId] = (voteCounts[targetId] ?? 0) + 1
        }

        // Find most voted player
        var mostVotedId: UInt? = nil
        var maxVotes = 0
        var hasTie = false

        for (playerId, count) in voteCounts {
            if count > maxVotes {
                maxVotes = count
                mostVotedId = playerId
                hasTie = false
            } else if count == maxVotes {
                hasTie = true
            }
        }

        // Imposter caught if majority vote, no tie
        return !hasTie && mostVotedId == roomState.imposterUserId
    }

    private func countVotesFor(playerId: UInt) -> Int {
        guard let roomState = agoraManager.roomState else { return 0 }
        return roomState.votes.values.filter { $0 == playerId }.count
    }

    private func getVotersFor(playerId: UInt) -> [String] {
        guard let roomState = agoraManager.roomState else { return [] }
        var voterNames: [String] = []

        for (voterId, targetId) in roomState.votes {
            if targetId == playerId {
                if let voter = roomState.players.first(where: { $0.id == voterId }) {
                    voterNames.append(voter.name)
                }
            }
        }

        return voterNames
    }

    private func calculateRoundScore(for playerId: UInt) -> Int {
        guard let roomState = agoraManager.roomState else { return 0 }

        let imposterCaught = calculateImposterCaught()

        if imposterCaught {
            // Player voted for imposter = +1
            if let target = roomState.votes[playerId], target == roomState.imposterUserId {
                return 1
            }
        } else {
            // Imposter escaped = imposter gets +2
            if playerId == roomState.imposterUserId {
                return 2
            }
        }

        return 0
    }

    private func rankColor(for index: Int) -> Color {
        switch index {
        case 0: return Color.yellow
        case 1: return Color.gray
        case 2: return Color.orange
        default: return Color.white.opacity(0.2)
        }
    }
}

#Preview {
    ResultsView(
        onNextRound: {},
        onReturnToLobby: {}
    )
    .environmentObject(AgoraManager())
}
