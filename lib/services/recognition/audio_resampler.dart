import 'dart:developer' as developer;
import 'dart:typed_data';

class DecodedAudio {
  final Uint8List data;
  final int channelCount;
  final int sampleRate;

  DecodedAudio({
    required this.data,
    required this.channelCount,
    required this.sampleRate,
  });
}

class AudioResampler {
  /// Resamples 16-bit PCM audio data from its input sample rate to the output sample rate.
  /// Uses linear interpolation.
  static DecodedAudio resample(DecodedAudio decodedAudio, int outputSampleRate) {
    developer.log("Resampler invoked: Input sample rate = ${decodedAudio.sampleRate}Hz, Output sample rate = ${outputSampleRate}Hz", name: "AudioResampler");
    if (decodedAudio.sampleRate == outputSampleRate) {
      developer.log("Input and output sample rates match. Skipping resampling.", name: "AudioResampler");
      return decodedAudio;
    }

    final inputData = decodedAudio.data;
    final byteData = ByteData.sublistView(inputData);
    final inputLength = inputData.length ~/ 2;
    developer.log("Input data contains $inputLength samples (${inputData.length} bytes)", name: "AudioResampler");
    
    final inputSamples = Int16List(inputLength);

    for (int i = 0; i < inputLength; i++) {
      inputSamples[i] = byteData.getInt16(i * 2, Endian.little);
    }

    final ratio = outputSampleRate / decodedAudio.sampleRate;
    final outputLength = (inputSamples.length * ratio).toInt();
    developer.log("Resampling ratio = $ratio, Calculated output samples length = $outputLength", name: "AudioResampler");
    
    final outputSamples = Int16List(outputLength);

    for (int i = 0; i < outputLength; i++) {
      final srcPos = i / ratio;
      final srcIndex = srcPos.toInt();
      final fraction = srcPos - srcIndex;

      int sample;
      if (srcIndex + 1 < inputSamples.length) {
        sample = (inputSamples[srcIndex] * (1.0 - fraction) + inputSamples[srcIndex + 1] * fraction).toInt();
      } else {
        sample = inputSamples[srcIndex];
      }
      outputSamples[i] = sample.clamp(-32768, 32767);
    }

    final outputBytes = Uint8List(outputLength * 2);
    final outByteData = ByteData.sublistView(outputBytes);
    for (int i = 0; i < outputLength; i++) {
      outByteData.setInt16(i * 2, outputSamples[i], Endian.little);
    }

    developer.log("Resampling completed successfully. Output size: ${outputBytes.length} bytes ($outputLength samples)", name: "AudioResampler");
    return DecodedAudio(
      data: outputBytes,
      channelCount: decodedAudio.channelCount,
      sampleRate: outputSampleRate,
    );
  }
}
