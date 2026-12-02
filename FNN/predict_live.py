# import os
# os.environ["QT_QPA_PLATFORM"] = "xcb"
# import cv2
# import numpy as np
# from tflite_runtime.interpreter import Interpreter

# interpreter = Interpreter(model_path="Models/sign_cnn_model.tflite")
# interpreter.allocate_tensors()
# input_details = interpreter.get_input_details()
# output_details = interpreter.get_output_details()

# label = ['A','B','C','D','E','F','G','H','I','J','K','L','M','N','Nothing','O','P','Q','R','S','Space','T','U','V','W','X','Y','Z']

# cap = cv2.VideoCapture(0)

# while True:
#     _, frame = cap.read()
#     frame = cv2.flip(frame, 1)

#     cv2.rectangle(frame, (0,40), (300,300), (0,165,255), 1)

#     cropframe = frame[40:300, 0:300]
#     cropframe = cv2.resize(cropframe, (224,224))
#     cropframe = cropframe.astype(np.float32) / 255.0
#     cropframe = np.expand_dims(cropframe, axis=0)

#     interpreter.set_tensor(input_details[0]['index'], cropframe)
#     interpreter.invoke()
#     pred = interpreter.get_tensor(output_details[0]['index'])[0]

#     prediction_label = label[pred.argmax()]
#     accu = "{:.2f}".format(np.max(pred) * 100)

#     cv2.rectangle(frame, (0,0), (300,40), (0,165,255), -1)

#     if prediction_label == 'Nothing':
#         cv2.putText(frame, "Nothing", (10,30), cv2.FONT_HERSHEY_SIMPLEX, 1, (255,255,255), 2, cv2.LINE_AA)
#     else:
#         cv2.putText(frame, f'{prediction_label}  {accu}%', (10,30), cv2.FONT_HERSHEY_SIMPLEX, 1, (255,255,255), 2, cv2.LINE_AA)

#     cv2.imshow("SignTalk", frame)
#     cv2.waitKey(27)

# cap.release()
# cv2.destroyAllWindows()



import os
os.environ["QT_QPA_PLATFORM"] = "xcb"
import cv2
import numpy as np
from tflite_runtime.interpreter import Interpreter
from collections import deque

# ── Load model ──────────────────────────────────────────────────
interpreter = Interpreter(model_path="Models/sign_cnn_model.tflite")
interpreter.allocate_tensors()
input_details  = interpreter.get_input_details()
output_details = interpreter.get_output_details()

label = ['A','B','C','D','E','F','G','H','I','J','K','L','M','N',
         'Nothing','O','P','Q','R','S','Space','T','U','V','W','X','Y','Z']

cap = cv2.VideoCapture(0)
ret, frame = cap.read()
fh, fw = frame.shape[:2]

# Box on right side
x1, y1 = fw - 320, fh//2 - 150
x2, y2 = fw - 20,  fh//2 + 150

# Sentence builder
current_sentence = ""
last_letter      = ""
stable_count     = 0
STABLE_FRAMES    = 20
frame_count      = 0
prediction_label = ""
accu             = "0"

print("✋ Show your hand in the box!")
print("Q=Quit | C=Clear")

while True:
    _, frame = cap.read()
    frame = cv2.flip(frame, 1)
    frame_count += 1

    # Predict every 3rd frame for speed
    if frame_count % 3 == 0:
        cropframe = frame[y1:y2, x1:x2]
        cropframe = cv2.resize(cropframe, (224,224))
        cropframe = cropframe.astype(np.float32) / 255.0
        cropframe = np.expand_dims(cropframe, axis=0)

        interpreter.set_tensor(input_details[0]['index'], cropframe)
        interpreter.invoke()
        pred = interpreter.get_tensor(output_details[0]['index'])[0]

        prediction_label = label[pred.argmax()]
        accu = "{:.2f}".format(np.max(pred) * 100)

        # Stable prediction → add to sentence
        if prediction_label != "Nothing":
            if prediction_label == last_letter:
                stable_count += 1
            else:
                stable_count = 0
                last_letter  = prediction_label

            if stable_count == STABLE_FRAMES:
                if prediction_label == "Space":
                    current_sentence += " "
                else:
                    current_sentence += prediction_label
                stable_count = 0
                print(f"Added '{prediction_label}' → '{current_sentence}'")
        else:
            stable_count = 0

    # ── Draw box ────────────────────────────────────────────────
    cv2.rectangle(frame, (x1,y1), (x2,y2), (0,165,255), 2)

    # Progress bar
    if stable_count > 0:
        progress = int((stable_count / STABLE_FRAMES) * (x2-x1))
        cv2.rectangle(frame, (x1, y2+5), (x1+progress, y2+20), (0,255,0), -1)
        cv2.rectangle(frame, (x1, y2+5), (x2, y2+20), (255,255,255), 1)

    # ── Top bar ─────────────────────────────────────────────────
    cv2.rectangle(frame, (0,0), (300,40), (0,165,255), -1)
    if prediction_label == 'Nothing':
        cv2.putText(frame, "Nothing", (10,30),
                    cv2.FONT_HERSHEY_SIMPLEX, 1, (255,255,255), 2, cv2.LINE_AA)
    else:
        cv2.putText(frame, f'{prediction_label}  {accu}%', (10,30),
                    cv2.FONT_HERSHEY_SIMPLEX, 1, (255,255,255), 2, cv2.LINE_AA)

    # ── Bottom bar — sentence ────────────────────────────────────
    cv2.rectangle(frame, (0, fh-50), (fw, fh), (20,20,20), -1)
    cv2.putText(frame, f"{current_sentence}_", (10, fh-15),
                cv2.FONT_HERSHEY_SIMPLEX, 0.9, (255,255,255), 2)

    cv2.imshow("SignTalk", frame)

    key = cv2.waitKey(27) & 0xFF
    if key == ord('q'):
        break
    elif key == ord('c'):
        current_sentence = ""
        print("Cleared.")

cap.release()
cv2.destroyAllWindows()
print(f"\n📝 Final: {current_sentence}")