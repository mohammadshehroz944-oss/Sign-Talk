import cv2
import mediapipe as mp
import os
import csv
import time

mp_hands = mp.solutions.hands
hands = mp_hands.Hands(
    static_image_mode=True,       # True = we're processing images, not video
    max_num_hands=1,
    min_detection_confidence=0.3
)

DATASET_PATH = "dataset/train"
OUTPUT_CSV = "data/landmarks.csv"

# Get all class folders (A-Z, nothing, space etc.)
classes = sorted(os.listdir(DATASET_PATH))
print(f"✅ Found {len(classes)} classes: {classes}")

# Create the CSV file
with open(OUTPUT_CSV, "w", newline="") as f:
    writer = csv.writer(f)

    # Header row: 42 numbers (x0,y0, x1,y1 ... x20,y20) + label
    header = []
    for i in range(21):
        header.append(f"x{i}")
        header.append(f"y{i}")
    header.append("label")
    writer.writerow(header)

    total_saved = 0
    total_skipped = 0
    start_time = time.time()

    for label in classes:
        class_path = os.path.join(DATASET_PATH, label)
        images = os.listdir(class_path)
        class_saved = 0

        print(f"\n🔍 Processing class '{label}' ({len(images)} images)...")

        for img_file in images:
            img_path = os.path.join(class_path, img_file)
            image = cv2.imread(img_path)

            if image is None:
                total_skipped += 1
                continue

            # Convert to RGB for MediaPipe
            rgb_image = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
            result = hands.process(rgb_image)

            if result.multi_hand_landmarks:
                landmarks = result.multi_hand_landmarks[0].landmark

                row = []
                for lm in landmarks:
                    row.append(round(lm.x, 6))
                    row.append(round(lm.y, 6))
                row.append(label)

                writer.writerow(row)
                total_saved += 1
                class_saved += 1
            else:
                total_skipped += 1

        print(f"   ✅ Saved {class_saved} landmarks for '{label}'")

    elapsed = round(time.time() - start_time, 1)
    print(f"\n🎉 Done! Saved {total_saved} rows, skipped {total_skipped} images.")
    print(f"⏱️ Time taken: {elapsed} seconds")
    print(f"📁 CSV saved to: {OUTPUT_CSV}")