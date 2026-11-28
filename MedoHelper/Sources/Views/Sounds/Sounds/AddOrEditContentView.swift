//
//  AddOrEditContentView.swift
//  MedoHelper
//
//  Created by Rafael Schmitt on 26/07/26.
//

import SwiftUI

/// Add/edit sheet shared by sounds and songs. A type toggle (create mode only) switches
/// which type-specific field (author vs. genre) is shown; everything else is common.
struct AddOrEditContentView: View {

    private let isEditing: Bool
    private let originalFileId: String
    private let originalDuration: Double
    private let sourceSong: Song?

    @State private var id: String
    @State private var contentType: ContentType
    @State private var title: String
    @State private var description: String
    @State private var isOffensive: Bool

    @State private var selectedAuthor: Author.ID?

    @State private var genres: [MusicGenre] = []
    @State private var selectedGenre: MusicGenre.ID?

    @State private var showFilePicker = false
    @State private var selectedFile: URL? = nil
    @State private var contentUpdateEventId: String = ""
    /// Set once the server has the content, so a failed upload can be sent again without
    /// creating it twice.
    @State private var createdContentId: String = ""

    // Alert
    @State private var showingAlert = false
    @State private var alertTitle = ""
    @State private var alertMessage = ""
    @State private var alertType: AlertType = .singleOptionInformative

    // Progress View
    @State private var showSendProgress = false
    @State private var progressAmount = 0.0
    @State private var totalAmount = 3.0
    @State private var modalMessage = ""

    // MARK: - Environment

    @Environment(\.dismiss) private var dismiss
    @Environment(AuthorStore.self) private var authorStore

    private let contentRepository: ContentRepositoryProtocol

    // MARK: - Computed Properties

    private var filename: String {
        return selectedFile?.lastPathComponent ?? ""
    }

    private var hasAllNecessaryData: Bool {
        let hasCommonData = title != "" && description != ""
        let hasTypeSpecificData = contentType == .sound ? selectedAuthor != nil : selectedGenre != nil
        if isEditing {
            return hasCommonData && hasTypeSpecificData
        } else {
            return hasCommonData && hasTypeSpecificData && selectedFile != nil
        }
    }

    private var idText: String {
        var text = "ID: \(id)"
        if !isEditing {
            text += " (recém criado)"
        }
        return text
    }

    private var isAwaitingFile: Bool {
        !createdContentId.isEmpty
    }

    private var contentNoun: String {
        contentType == .sound ? "O som" : "A música"
    }

    private var titleText: String {
        if isEditing {
            return contentType == .sound ? "Editando Som \"\(title)\"" : "Editando Música \"\(title)\""
        } else {
            return contentType == .sound ? "Criando Novo Som" : "Criando Nova Música"
        }
    }

    private var creationFailureTitle: String {
        contentType == .sound ? "Falha ao Criar Som" : "Falha ao Criar Música"
    }

    private var updateFailureTitle: String {
        contentType == .sound ? "Falha ao Atualizar o Som" : "Falha ao Atualizar a Música"
    }

    // MARK: - Initializer

    init(
        item: ContentListItem? = nil,
        contentRepository: ContentRepositoryProtocol
    ) {
        self.isEditing = item != nil
        self.contentRepository = contentRepository

        self._id = State(initialValue: item?.id ?? UUID().uuidString)
        self._contentType = State(initialValue: item?.contentType ?? .sound)
        self._title = State(initialValue: item?.title ?? "")
        self._description = State(initialValue: item?.description ?? "")
        self._isOffensive = State(initialValue: item?.isOffensive ?? false)

        if let authorId = item?.sound?.authorId, !authorId.isEmpty {
            self._selectedAuthor = State(initialValue: authorId)
        }

        self.originalFileId = item?.sound?.filename ?? item?.song?.filename ?? ""
        self.originalDuration = item?.duration ?? 0
        self.sourceSong = item?.song
    }

    // MARK: - View Body

    var body: some View {
        VStack(spacing: 30) {
            HStack {
                Text(titleText)
                    .font(.title)
                    .bold()

                Spacer()
            }

            HStack {
                Text(idText)
                    .foregroundColor(isEditing ? .primary : .gray)

                Spacer()
            }

            // Once the content exists on the server, only the file can still go.
            Group {
                if !isEditing {
                    Picker("Tipo: ", selection: $contentType) {
                        Text("Som").tag(ContentType.sound)
                        Text("Música").tag(ContentType.song)
                    }
                    .pickerStyle(.segmented)
                }

                TextField(contentType == .sound ? "Título do Som" : "Título da Música", text: $title)

                TextField(contentType == .sound ? "Descrição do Som" : "Descrição da Música", text: $description)

                if contentType == .sound {
                    Picker("Autor: ", selection: $selectedAuthor) {
                        Text("<Nenhum Autor selecionado>").tag(nil as Author.ID?)
                        ForEach(authorStore.authors) { author in
                            Text(author.name).tag(Optional(author.id))
                        }
                    }
                } else {
                    Picker("Gênero: ", selection: $selectedGenre) {
                        Text("<Nenhum Gênero Musical selecionado>").tag(nil as MusicGenre.ID?)
                        ForEach(genres) { genre in
                            Text(genre.name).tag(Optional(genre.id))
                        }
                    }
                }
            }
            .disabled(isAwaitingFile)

            if !isEditing {
                HStack(spacing: 30) {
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
                }
                .disabled(isAwaitingFile)
            }

            if isAwaitingFile {
                Text("\(contentNoun) já está no servidor, mas o app só vai mostrar depois que o arquivo chegar lá.")
                    .foregroundColor(.orange)
                    .fixedSize()
            }

            Toggle("É ofensivo", isOn: $isOffensive)
                .disabled(isAwaitingFile)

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
                    Task {
                        if isEditing {
                            await updateContent()
                        } else if isAwaitingFile {
                            await uploadFileAndPublish()
                        } else {
                            await createContent()
                        }
                    }
                } label: {
                    Text(isEditing ? "Atualizar" : (isAwaitingFile ? "Enviar Arquivo de Novo" : "Criar"))
                        .padding(.horizontal)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!hasAllNecessaryData)
            }
        }
        .padding(.all, 26)
        .onAppear {
            loadGenres()
        }
        .disabled(showSendProgress)
        .sheet(isPresented: $showSendProgress) {
            SendingProgressView(
                message: modalMessage,
                currentAmount: progressAmount,
                totalAmount: totalAmount
            )
        }
        .alert(isPresented: $showingAlert) {
            Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK")))
        }
    }

    // MARK: - Functions

    /// Creates the content, hidden from the app, then sends its file and only then makes
    /// it visible, so the app never sees a sound or song whose file isn't there.
    private func createContent() async {
        totalAmount = 3
        progressAmount = 0
        showSendProgress = true
        modalMessage = "Enviando Dados..."

        if contentType == .sound {
            guard selectedAuthor != nil else {
                alertType = .singleOptionInformative
                alertTitle = "Dados Incompletos"
                alertMessage = "Selecione um Autor."
                showSendProgress = false
                return showingAlert = true
            }
        } else {
            guard selectedGenre != nil else {
                alertType = .singleOptionInformative
                alertTitle = "Dados Incompletos"
                alertMessage = "Selecione um Gênero Musical."
                showSendProgress = false
                return showingAlert = true
            }
        }
        guard let fileURL = selectedFile else {
            showSendProgress = false
            return
        }
        guard let duration = await FileHelper.getDuration(of: fileURL) else {
            alertType = .singleOptionInformative
            alertTitle = creationFailureTitle
            alertMessage = "Não foi possível ler a duração do arquivo."
            showSendProgress = false
            return showingAlert = true
        }

        let content = MedoContent(
            id: UUID(uuidString: id) ?? UUID(),
            title: title,
            authorId: contentType == .sound ? (selectedAuthor ?? "") : "",
            description: description,
            fileId: "",
            creationDate: Date.now.iso8601String,
            duration: duration,
            isOffensive: isOffensive,
            musicGenre: contentType == .song ? selectedGenre : nil,
            contentType: contentType,
            isHidden: false
        )
        print(content)
        do {
            guard let response = try await contentRepository.create(content: content) else {
                alertType = .singleOptionInformative
                alertTitle = creationFailureTitle
                alertMessage = "O servidor não retornou a resposta esperada."
                showSendProgress = false
                return showingAlert = true
            }

            guard !response.eventId.isEmpty else {
                alertType = .singleOptionInformative
                alertTitle = creationFailureTitle
                alertMessage = "O eventId retornado pelo servidor está vazio. Sem um eventId válido não é possível definir o UpdateEvent como visível mais para frente."
                showSendProgress = false
                return showingAlert = true
            }

            guard !response.contentId.isEmpty else {
                alertType = .singleOptionInformative
                alertTitle = creationFailureTitle
                alertMessage = "O contentId retornado pelo servidor está vazio. Sem um contentId válido não é possível enviar o arquivo."
                showSendProgress = false
                return showingAlert = true
            }

            contentUpdateEventId = response.eventId
            createdContentId = response.contentId
        } catch {
            print(error)
            alertType = .singleOptionInformative
            alertTitle = creationFailureTitle
            alertMessage = error.localizedDescription
            showSendProgress = false
            return showingAlert = true
        }

        await uploadFileAndPublish()
    }

    /// The second half of creating: also what "Enviar Arquivo de Novo" runs after a failed upload.
    private func uploadFileAndPublish() async {
        guard let fileURL = selectedFile, !createdContentId.isEmpty else { return }

        totalAmount = 3
        progressAmount = 1
        modalMessage = "Enviando Arquivo..."
        showSendProgress = true

        do {
            try await contentRepository.uploadFile(at: fileURL, contentType: contentType, contentId: createdContentId)
        } catch {
            print(error)
            alertType = .singleOptionInformative
            alertTitle = "Falha ao Enviar o Arquivo"
            alertMessage = "\(error.localizedDescription)\n\n\(contentNoun) já foi criado(a), mas segue invisível para o app. Clique em Enviar Arquivo de Novo para tentar outra vez."
            showSendProgress = false
            return showingAlert = true
        }

        progressAmount = 2
        await setVisibility(ofUpdate: contentUpdateEventId, to: true)
    }

    private func updateContent() async {
        totalAmount = 2
        showSendProgress = true
        modalMessage = "Enviando Dados..."

        if contentType == .sound {
            guard selectedAuthor != nil else {
                alertType = .singleOptionInformative
                alertTitle = "Dados Incompletos"
                alertMessage = "Selecione um Autor."
                showSendProgress = false
                return showingAlert = true
            }
        } else {
            guard selectedGenre != nil else {
                alertType = .singleOptionInformative
                alertTitle = "Dados Incompletos"
                alertMessage = "Selecione um Gênero Musical."
                showSendProgress = false
                return showingAlert = true
            }
        }

        let content = MedoContent(
            id: UUID(uuidString: id) ?? UUID(),
            title: title,
            authorId: contentType == .sound ? (selectedAuthor ?? "") : "",
            description: description,
            fileId: originalFileId,
            creationDate: Date.now.iso8601String,
            duration: originalDuration,
            isOffensive: isOffensive,
            musicGenre: contentType == .song ? selectedGenre : nil,
            contentType: contentType,
            isHidden: false
        )
        print(content)
        do {
            try await contentRepository.update(content: content)

            progressAmount = 2

            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(600)) {
                showSendProgress = false
                dismiss()
            }
        } catch {
            alertType = .singleOptionInformative
            alertTitle = updateFailureTitle
            alertMessage = error.localizedDescription
            showSendProgress = false
            return showingAlert = true
        }
    }

    private func loadGenres() {
        Task {
            let url = URL(string: serverPath + "v3/all-music-genres")!
            do {
                genres = try await APIClient().get(from: url)
                genres.sort(by: { $0.name.preparedForComparison() < $1.name.preparedForComparison() })

                if let song = sourceSong, !song.genreId.isEmpty {
                    selectedGenre = song.genreId
                }
            } catch {
                print(error.localizedDescription)
            }
        }
    }

    private func setVisibility(ofUpdate updateId: String, to newValue: Bool) async {
        modalMessage = "Publicando..."
        showSendProgress = true

        let url = URL(string: serverPath + "v3/change-update-visibility/\(updateId)/\(newValue == true ? "1" : "0")")!

        do {
            let response = try await APIClient().put(in: url, data: Optional<String>.none, password: Secrets.assetOperationPassword)

            guard response else {
                alertType = .singleOptionInformative
                alertTitle = "Falha ao Tentar Tornar a Atualização Visível"
                alertMessage = "Houve uma falha."
                showSendProgress = false
                return showingAlert = true
            }

            progressAmount = totalAmount

            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(600)) {
                showSendProgress = false
                dismiss()
            }
        } catch {
            alertType = .singleOptionInformative
            alertTitle = "Falha ao Tentar Tornar a Atualização Visível"
            alertMessage = error.localizedDescription
            showSendProgress = false
            return showingAlert = true
        }
    }
}

// MARK: - Preview

#Preview {
    AddOrEditContentView(contentRepository: ContentRepository())
        .environment(AuthorStore())
}
