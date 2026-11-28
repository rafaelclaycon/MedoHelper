//
//  ReplaceFileOnServerView.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 26/05/23.
//

import SwiftUI

struct ReplaceSoundFileOnServerView: View {
    
    @State private var showFilePicker = false
    @State private var selectedFile: URL? = nil
    
    // Alert
    @State private var showingAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var alertType: AlertType = .singleOptionError
    
    // Progress View
    @State private var showSendProgress = false
    @State private var progressAmount = 0.0
    @State private var modalMessage = ""

    // MARK: - Environment

    @EnvironmentObject var helper: ReplaceSoundHelper

    // MARK: - Computed Properties

    private var sound: Sound? {
        helper.sound
    }

    private var soundId: String {
        if let sound {
            return sound.id
        } else {
            return ""
        }
    }

    private var soundTitle: String {
        if let sound {
            return sound.title
        } else {
            return ""
        }
    }

    private var filename: String {
        return selectedFile?.lastPathComponent ?? ""
    }

    // MARK: - Environment

    @Environment(\.dismiss) var dismiss

    private let contentRepository: ContentRepositoryProtocol = ContentRepository()

    /// Sending the file, then the two UpdateEvents that tell the app to download it again.
    private static let stepCount = 3.0

    // MARK: - View Body

    var body: some View {
        VStack(spacing: 30) {
            HStack {
                Text("Substituir Arquivo do Som \"\(soundTitle)\"")
                    .font(.title)
                    .bold()
                
                Spacer()
            }
            
            Text("1. Selecione o arquivo modificado.\n2. Clique em **Enviar novo arquivo**. Ele substitui o arquivo atual no servidor e avisa o app para baixá-lo de novo, com a nova duração.")
            
            Button("Selecionar arquivo...") {
                showFilePicker = true
            }
            .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.mp3]) { result in
                do {
                    selectedFile = try result.get()
                    print(selectedFile as Any)
                } catch {
                    print("Error selecting file: \(error.localizedDescription)")
                }
            }
            
            Text(filename)
            
            Spacer()
            
            HStack(spacing: 15) {
                Spacer()
                
                Button {
                    dismiss()
                } label: {
                    Text("Cancelar")
                        .padding(.horizontal)
                }
                .keyboardShortcut(.cancelAction)
                
                Button {
                    replaceFile()
                } label: {
                    Text("Enviar novo arquivo")
                        .padding(.horizontal)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(selectedFile == nil)
            }
        }
        .padding(.all, 26)
        .sheet(isPresented: $showSendProgress) {
            SendingProgressView(
                message: modalMessage,
                currentAmount: progressAmount,
                totalAmount: Self.stepCount
            )
        }
        .alert(isPresented: $showingAlert) {
            switch alertType {
            case .singleOptionInformative:
                return Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK"), action: {
                    dismiss()
                }))
                
            default:
                return Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK")))
            }
        }
    }

    // MARK: - Functions

    private func replaceFile() {
        Task {
            guard let fileURL = selectedFile else { return }

            progressAmount = 0
            modalMessage = "Enviando Arquivo..."
            showSendProgress = true

            do {
                try await contentRepository.uploadFile(at: fileURL, contentType: .sound, contentId: soundId)
            } catch {
                print(error)
                return showError(title: "Falha ao Enviar o Arquivo", error: error)
            }

            progressAmount = 1
            modalMessage = "Criando Eventos de Atualização..."

            do {
                try await createFileUpdatedUpdateEvent()
            } catch {
                print(error)
                return showError(title: "Falha ao Criar Evento de Atualização de Arquivo", error: error)
            }

            progressAmount = 2

            do {
                try await createDurationChangedUpdateEvent()
            } catch {
                print(error)
                return showError(title: "Falha ao Criar Evento de Atualização de Duração", error: error)
            }

            progressAmount = Self.stepCount
            showSendProgress = false
            alertTitle = "Arquivo Atualizado com Sucesso"
            alertMessage = ""
            alertType = .singleOptionInformative
            showingAlert = true
        }
    }

    private func showError(title: String, error: Error) {
        alertTitle = title
        alertMessage = error.localizedDescription
        alertType = .singleOptionError
        showSendProgress = false
        showingAlert = true
    }

    private func createFileUpdatedUpdateEvent() async throws {
        let url = URL(string: serverPath + "v3/update-content-file/sound/\(soundId)")!
        _ = try await APIClient().post(data: nil as String?, to: url, password: Secrets.assetOperationPassword)
    }
    
    private func createDurationChangedUpdateEvent() async throws {
        let url = URL(string: serverPath + "v3/update-content")!
        
        guard let fileURL = selectedFile else { throw ReplaceSoundFileOnServerViewError.couldNotGetFile }
        guard let newDuration = await FileHelper.getDuration(of: fileURL) else { throw ReplaceSoundFileOnServerViewError.unableToCalculateNewDuration }

        guard let sound else { throw ReplaceSoundFileOnServerViewError.soundObjectNotAvailable }

        let content = MedoContent(sound: sound, authorId: sound.authorId, duration: newDuration)
        let _: Bool = try await APIClient().put(in: url, data: content, password: Secrets.assetOperationPassword)
    }
}

//#Preview {
//    ReplaceSoundFileOnServerView(isBeingShown: .constant(true), sound: Sound(title: ""))
//}

enum ReplaceSoundFileOnServerViewError: Error {
    
    case couldNotGetFile, unableToCalculateNewDuration, soundObjectNotAvailable
}

extension ReplaceSoundFileOnServerViewError: LocalizedError {
    
    public var errorDescription: String? {
        switch self {
        case .couldNotGetFile:
            return NSLocalizedString("Não conseguiu obter o arquivo do som.", comment: "")
        case .unableToCalculateNewDuration:
            return NSLocalizedString("Não conseguiu calcular a nova duração.", comment: "")
        case .soundObjectNotAvailable:
            return NSLocalizedString("Objeto do Som não disponível.", comment: "")
        }
    }
}
