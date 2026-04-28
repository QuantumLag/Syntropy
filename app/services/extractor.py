import PIL.Image
import pdfplumber
import speech_recognition as sr
import logging

# A Logger writes errors to a file or a cloud console (like Google Cloud Logging). 
# Using __name__ ensures that the logs tell you exactly which file the error happened in.
logger = logging.getLogger(__name__)

def image_input(path):
    try:
        return PIL.Image.open(path)
    except Exception as e:
        logger.error(f"Error opening image {path}: {e}")
        raise
# To be done later: Google Cloud Speech-to-Text (Chirp) for better accuracy with local accents.
def audio_to_text(path):
    try:
        r = sr.Recognizer()
        with sr.AudioFile(path) as source:
            audio = r.record(source)
        recognize_google = getattr(r, "recognize_google", None)
        if not callable(recognize_google):
            raise RuntimeError("SpeechRecognition Google recognizer is unavailable")
        return recognize_google(audio)
    except sr.UnknownValueError:
        logger.error(f"Could not understand audio from {path}")
        raise ValueError("Audio could not be transcribed")
    except sr.RequestError as e:
        logger.error(f"Error accessing Google Speech Recognition API: {e}")
        raise
    except Exception as e:
        logger.error(f"Error processing audio {path}: {e}")
        raise
# To be done later: Google Document AI—it handles both "digital" and "scanned" PDFs perfectly.
def pdf_to_text(path):
    try:
        text = ""
        with pdfplumber.open(path) as pdf:
            for page in pdf.pages:
                text += page.extract_text() or ""
        return text
    except Exception as e:
        logger.error(f"Error extracting text from pdf {path}: {e}")
        raise

def extract_content(path, file_type):
    if file_type == "image":
        return image_input(path)

    elif file_type == "audio":
        return audio_to_text(path)

    elif file_type == "pdf":
        return pdf_to_text(path)

    elif file_type == "text":
        try:
            with open(path, "r") as f:
                return f.read()
        except Exception as e:
            logger.error(f"Error reading text file {path}: {e}")
            raise

    else:
        raise ValueError("Unsupported file type")