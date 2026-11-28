import SwiftUI

struct ContentView: View {
    @StateObject private var bridge = BridgeServer()

    var body: some View {
        VStack(spacing: 18) {
            Text("LetrasCine")
                .font(.largeTitle.bold())
            Text(bridge.status)
                .font(.subheadline)
                .foregroundStyle(bridge.isRunning ? .green : .secondary)

            Button(bridge.isRunning ? "Detener puente" : "Iniciar puente") {
                bridge.isRunning ? bridge.stop() : bridge.start()
            }
            .buttonStyle(.borderedProminent)

            Button("Probar letras en Minecraft") {
                bridge.sendMinecraftCommand("scriptevent lyr:test")
            }
            .buttonStyle(.bordered)
            .disabled(!bridge.isRunning)

            Text("En Minecraft Bedrock, el complemento debe estar activo y el mundo debe permitir conexiones WebSocket.")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Text("Puerto local: 19131")
                .font(.caption.monospaced())
        }
        .padding(24)
    }
}
