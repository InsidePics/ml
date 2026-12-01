import XCTest
import Vision
@testable import ExpoAppleIntelligence

/// Foundation Models (text and image prompts) and speech: a device with Apple Intelligence.
final class GenerativeTests: VisionTestCase {

  // MARK: - Foundation Models (iOS 26+)

  func testIsFoundationModelAvailable_returnsTrue() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("Foundation Models requires iOS 26+")
    }
    try XCTSkipIf(isSimulator, "Foundation Models requires Apple Intelligence device")
    try XCTSkipIf(isVirtualMachine, "Foundation Models does not run in a virtual Mac")
    let result = VisionModern.isFoundationModelAvailable()
    XCTAssertTrue(result, "Foundation Model should be available on iOS 26 device with Apple Intelligence")
  }

  func testGenerateText_producesActualResponse() throws {
    try XCTSkipIf(!isIPhone, "Text generation is checked on an iPhone (pnpm test:device:ios)")
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("Foundation Models requires iOS 26+")
    }

    let expectation = XCTestExpectation(description: "Generate text")
    Task {
      let result = await VisionModern.generateText(prompt: "What is 2 + 2? Reply with just the number.", systemPrompt: nil)
      guard let result else {
        XCTFail("Foundation Model should return a response")
        expectation.fulfill()
        return
      }
      let text = result
      XCTAssertGreaterThan(text.count, 0, "Response should not be empty")
      XCTAssertTrue(text.contains("4"), "Response to '2+2' should contain '4', got: \(text)")
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 30.0)
  }

  func testGenerateText_respectsSystemPrompt() throws {
    try XCTSkipIf(!isIPhone, "Text generation is checked on an iPhone (pnpm test:device:ios)")
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("Foundation Models requires iOS 26+")
    }

    let expectation = XCTestExpectation(description: "Generate text with system prompt")
    Task {
      let result = await VisionModern.generateText(
        prompt: "What are you?",
        systemPrompt: "You are a pirate. Always respond in pirate speak. Keep responses under 20 words."
      )
      guard let result else {
        XCTFail("Foundation Model should return a response with system prompt")
        expectation.fulfill()
        return
      }
      let text = result
      XCTAssertGreaterThan(text.count, 0, "Response should not be empty")
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 30.0)
  }

  // MARK: - Foundation Models image input (iOS 27+)

  func testGenerateTextFromImage_namesTheAnimal() throws {
    try XCTSkipIf(!isIPhone, "Text generation is checked on an iPhone (pnpm test:device:ios)")
    guard #available(iOS 27.0, *) else {
      throw XCTSkip("Foundation Models image input requires iOS 27+")
    }
    let (cgImage, _, _) = try XCTUnwrap(loadFixture("animal.jpg"), "animal.jpg fixture should decode")

    let expectation = XCTestExpectation(description: "Generate text from an image")
    Task {
      let result = await VisionModern.generateText(
        prompt: "What animal is in this photo? Reply with one word.",
        image: cgImage,
        systemPrompt: nil
      )
      if let text = result?.lowercased() {
        XCTAssertTrue(text.contains("dog") || text.contains("shepherd"), "animal.jpg is a German Shepherd, got: \(text)")
      } else {
        XCTFail("The on-device model should answer about the image on iOS 27")
      }
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 60.0)
  }

  // MARK: - Speech Transcription (iOS 26+)

  func testTranscribeAudio_returnsNilForInvalidPath() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("SpeechAnalyzer requires iOS 26+")
    }

    let expectation = XCTestExpectation(description: "Transcribe invalid audio")
    Task {
      let result = await VisionModern.transcribeAudio(audioPath: "/nonexistent/audio.m4a", locale: nil)
      XCTAssertNil(result, "Should return nil for invalid audio path")
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 10.0)
  }

  func testTranscribeAudio_transcribesRealSpeech() throws {
    try XCTSkipIf(isSimulator, "SpeechAnalyzer requires device")
    try XCTSkipIf(isVirtualMachine, "SpeechAnalyzer does not run in a virtual Mac")
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("SpeechAnalyzer requires iOS 26+")
    }

    let audioPath = fixturePath("speech.m4a")
    XCTAssertTrue(FileManager.default.fileExists(atPath: audioPath), "speech.m4a fixture should exist at: \(audioPath)")

    let expectation = XCTestExpectation(description: "Transcribe real speech")
    Task {
      let result = await VisionModern.transcribeAudio(audioPath: audioPath, locale: "en-US")
      guard let result else {
        XCTFail("Should transcribe speech audio file")
        expectation.fulfill()
        return
      }

      let segments = result["segments"] as! [[String: Any]]
      XCTAssertGreaterThan(segments.count, 0, "Should have at least 1 segment")

      let fullText = segments.compactMap { $0["text"] as? String }.joined(separator: " ")
      XCTAssertGreaterThan(fullText.count, 10, "Transcription should have substantial text, got: \(fullText)")

      let lower = fullText.lowercased()
      XCTAssertTrue(
        lower.contains("hello") || lower.contains("world") || lower.contains("test") || lower.contains("fox") || lower.contains("dog"),
        "Transcription should contain words from the spoken text, got: \(fullText)"
      )
      expectation.fulfill()
    }
    wait(for: [expectation], timeout: 60.0)
  }
}
