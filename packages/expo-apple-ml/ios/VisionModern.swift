import Vision
import CoreImage
import AVFAudio

#if canImport(UIKit)
import UIKit
#endif

#if canImport(FoundationModels)
import FoundationModels
#endif

#if canImport(Speech)
import Speech
#endif

/// iOS 18+/macOS 15+ and iOS 26+/macOS 26+ Vision APIs (Swift-native, async/await).
enum VisionModern {

  // MARK: - Aesthetics (iOS 18+ / macOS 15+)

  @available(iOS 18.0, macOS 15.0, *)
  static func processAesthetics(_ results: [Any]?) -> [String: Any]? {
    guard let obs = results?.first as? VNImageAestheticsScoresObservation else { return nil }
    return ["overallScore": Double(obs.overallScore), "isUtility": obs.isUtility]
  }

  // MARK: - Lens Smudge (iOS 26+ / macOS 26+)

  @available(iOS 26.0, macOS 26.0, *)
  static func detectLensSmudge(cgImage: CGImage) async -> [String: Any]? {
    let ciImage = CIImage(cgImage: cgImage)
    let request = DetectLensSmudgeRequest()
    guard let obs = try? await request.perform(on: ciImage) else { return nil }
    return ["confidence": obs.confidence]
  }

  // MARK: - Document Recognition (iOS 26+ / macOS 26+)

  @available(iOS 26.0, macOS 26.0, *)
  static func recognizeDocument(cgImage: CGImage) async -> [String: Any]? {
    let ciImage = CIImage(cgImage: cgImage)
    let request = RecognizeDocumentsRequest()
    guard let docObs = try? await request.perform(on: ciImage).first else { return nil }
    let doc = docObs.document
    return processDocument(doc)
  }

  @available(iOS 26.0, macOS 26.0, *)
  private static func processDocument(_ doc: DocumentObservation.Container) -> [String: Any] {
    let paragraphs: [[String: Any]] = doc.paragraphs.map { para in
      var detectedData: [[String: Any]] = []
      for item in para.detectedData {
        detectedData.append([
          "type": detectedDataType(item),
          "value": "\(item.match)",
          "boundingBox": VisionHelpers.rawRect(item.boundingRegion.boundingBox.cgRect),
        ])
      }
      return [
        "text": para.transcript,
        "boundingBox": VisionHelpers.rawRect(para.boundingRegion.boundingBox.cgRect),
        "detectedData": detectedData,
      ]
    }

    let tables: [[String: Any]] = doc.tables.enumerated().map { (_, table) in
      var cells: [[String: Any]] = []
      for (rowIdx, row) in table.rows.enumerated() {
        for (colIdx, cell) in row.enumerated() {
          let text = cell.content.paragraphs.map { $0.transcript }.joined(separator: "\n")
          cells.append(["text": text, "row": rowIdx, "column": colIdx])
        }
      }
      return [
        "cells": cells,
        "boundingBox": VisionHelpers.rawRect(table.boundingRegion.boundingBox.cgRect),
      ]
    }

    let lists: [[String: Any]] = doc.lists.map { list in
      let items: [[String: Any]] = list.items.map { item in
        [
          "text": item.itemString,
          "marker": item.markerString,
        ]
      }
      return [
        "items": items,
        "boundingBox": VisionHelpers.rawRect(list.boundingRegion.boundingBox.cgRect),
      ]
    }

    let barcodes: [[String: Any]] = doc.barcodes.map { barcode in
      [
        "value": barcode.payloadString ?? "",
        "symbology": "\(barcode.symbology)",
        "boundingBox": VisionHelpers.rawRect(barcode.boundingRegion.boundingBox.cgRect),
      ]
    }

    return ["paragraphs": paragraphs, "tables": tables, "lists": lists, "barcodes": barcodes]
  }

  @available(iOS 26.0, macOS 26.0, *)
  private static func detectedDataType(_ data: DocumentObservation.Container.DataDetectorMatch) -> String {
    switch data.match.details {
    case .emailAddress: return "email"
    case .phoneNumber: return "phoneNumber"
    case .link: return "url"
    case .calendarEvent: return "calendarEvent"
    case .postalAddress: return "postalAddress"
    case .moneyAmount: return "moneyAmount"
    case .measurement: return "measurement"
    default: return "unknown"
    }
  }

  // MARK: - Foundation Models (iOS 26+)

  @available(iOS 26.0, *)
  static func isFoundationModelAvailable() -> Bool {
    #if canImport(FoundationModels)
    return SystemLanguageModel.default.availability == .available
    #else
    return false
    #endif
  }

  @available(iOS 26.0, *)
  static func generateText(prompt: String, systemPrompt: String?) async -> String? {
    #if canImport(FoundationModels)
    guard SystemLanguageModel.default.availability == .available else { return nil }
    return await respond(Prompt(prompt), systemPrompt: systemPrompt)
    #else
    return nil
    #endif
  }

  /// `prompt` about `image` (upright), answered by the on-device model. Needs
  /// iOS 27 / macOS 27 and a model that takes images (`.vision`); nil
  /// otherwise. Built only by a Swift 6.4 compiler (Xcode 27), whose SDK has
  /// image attachments.
  @available(iOS 26.0, macOS 26.0, *)
  static func generateText(prompt: String, image: CGImage, systemPrompt: String?) async -> String? {
    #if canImport(FoundationModels) && compiler(>=6.4)
    guard #available(iOS 27.0, macOS 27.0, *) else { return nil }
    let model = SystemLanguageModel.default
    guard model.availability == .available, model.capabilities.contains(.vision) else { return nil }
    return await respond(Prompt { FoundationModels.Attachment(image); prompt }, systemPrompt: systemPrompt)
    #else
    return nil
    #endif
  }

  #if canImport(FoundationModels)
  @available(iOS 26.0, *)
  private static func respond(_ prompt: Prompt, systemPrompt: String?) async -> String? {
    let session = LanguageModelSession(instructions: systemPrompt)
    return try? await session.respond(to: prompt).content
  }
  #endif

  // MARK: - Speech Transcription (iOS 26+)

  @available(iOS 26.0, *)
  static func transcribeAudio(audioPath: String, locale: String?) async -> [String: Any]? {
    #if canImport(Speech)
    let url: URL
    if audioPath.hasPrefix("file://") {
      guard let parsed = URL(string: audioPath) else { return nil }
      url = parsed
    } else {
      url = URL(fileURLWithPath: audioPath)
    }

    guard let audioFile = try? AVAudioFile(forReading: url) else { return nil }

    let loc = locale != nil ? Locale(identifier: locale!) : .current

    do {
      let transcriber = SpeechTranscriber(locale: loc, preset: .transcription)
      _ = try await SpeechAnalyzer(
        inputAudioFile: audioFile,
        modules: [transcriber],
        finishAfterFile: true
      )

      var segments: [[String: Any]] = []
      for try await result in transcriber.results {
        let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
          segments.append(["text": text])
        }
      }

      if segments.isEmpty { return nil }
      return ["segments": segments]
    } catch {
      return nil
    }
    #else
    return nil
    #endif
  }
}
