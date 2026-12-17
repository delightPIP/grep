/// 글 본문과 북마크 파일의 크기 상한, MB(COM-005 값). 판정은 서버가 하고, 클라이언트는 문구의 숫자로만 쓴다.
public enum ContentLimits {
    public static let textMegabytes = 2
    public static let importMegabytes = 8
}
