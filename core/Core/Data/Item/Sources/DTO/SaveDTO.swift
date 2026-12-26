import CommonData
import ItemDomain

/// 저장 요청(api/openapi.yaml `saveItem`). nil인 칸은 보내지 않는다.
public struct SaveRequestDTO: Encodable, Equatable, Sendable {
    enum Kind: String, Encodable, Sendable {
        case link
        case text
        case file
    }

    let kind: Kind
    var url: String?
    var text: String?
    var uploadId: String?

    init(_ request: SaveRequest) {
        switch request {
        case .link(let url): self.init(kind: .link, url: url)
        case .text(let text): self.init(kind: .text, text: text)
        case .file(let uploadID): self.init(kind: .file, uploadId: uploadID)
        }
    }

    private init(kind: Kind, url: String? = nil, text: String? = nil, uploadId: String? = nil) {
        self.kind = kind
        self.url = url
        self.text = text
        self.uploadId = uploadId
    }
}

/// 저장 응답.
public struct SaveResultDTO: Decodable, Equatable, Sendable {
    enum Result: String, Decodable, Sendable {
        case saved
        case duplicate
        case inTrash
    }

    let result: Result
    let item: ItemSummaryDTO

    func toDomain() -> SaveOutcome {
        switch result {
        case .saved: .saved(item.toDomain())
        case .duplicate: .duplicate(item.toDomain())
        case .inTrash: .inTrash(item.toDomain())
        }
    }
}

/// 업로드 자리 요청(api/openapi.yaml `createUpload`).
public struct UploadRequestDTO: Encodable, Equatable, Sendable {
    let fileName: String
    let size: Int
}

/// 업로드 자리.
public struct UploadSlotDTO: Decodable, Equatable, Sendable {
    let uploadId: String
    let uploadUrl: String
}
