// ============================================================
// Symbiont Counter - Interactive Semi-Manual Macro
// Works on pre-processed 8-bit .tif files (red channel)
// Pipeline: RenyiEntropy threshold -> Analyze Particles -> Review
// ============================================================
// PARAMETERS - adjust if needed
// ============================================================

MIN_SIZE = 10;       // Minimum particle size in pixels
MAX_SIZE = 500;     // Maximum particle size in pixels

// ============================================================
// MAIN SCRIPT
// ============================================================

inputDir = getDirectory("Select folder containing .tif files");
outputCSV = inputDir + "symbiont_counts.csv";

// Check if CSV already exists (resuming a session)
if (File.exists(outputCSV)) {
    resume = getBoolean("A results file already exists in this folder.\nDo you want to resume from where you left off?\n(Yes = skip already-counted images, No = overwrite and start fresh)");
    if (!resume) {
        File.delete(outputCSV);
    }
}

// Write header if starting fresh
if (!File.exists(outputCSV)) {
    f = File.open(outputCSV);
    print(f, "filename,symbiont_count,notes");
    File.close(f);
}

// Read already-processed filenames if resuming
processedFiles = File.openAsString(outputCSV);

// Get file list
fileList = getFileList(inputDir);
nTIF = 0;
for (i = 0; i < fileList.length; i++) {
    if (endsWith(toLowerCase(fileList[i]), ".tif") || endsWith(toLowerCase(fileList[i]), ".tiff")) {
        nTIF++;
    }
}

if (nTIF == 0) exit("No .tif files found in the selected folder.");

run("Set Measurements...", "area mean fit shape feret's redirect=None decimal=3");

fileIndex = 0;
for (i = 0; i < fileList.length; i++) {

    filename = fileList[i];
    if (!endsWith(toLowerCase(filename), ".tif") && !endsWith(toLowerCase(filename), ".tiff")) continue;

    fileIndex++;

    // Skip if already processed
    if (indexOf(processedFiles, filename) >= 0) {
        showStatus("Skipping already-processed: " + filename);
        continue;
    }

    showStatus("Image " + fileIndex + " of " + nTIF + ": " + filename);
    filepath = inputDir + filename;

    // Open tif and convert to RGB so ROI overlays show in colour
    open(filepath);
    originalTitle = getTitle();
    run("Grays");
    run("RGB Color");

    // Run detection and overlay ROIs onto the original image
    autoCount = runDetection(originalTitle);

    // Show dialog
    counting = true;
    finalCount = -1;
    notes = "auto";

    while (counting) {

        Dialog.create("Symbiont Counter  —  Image " + fileIndex + " of " + nTIF);
        Dialog.addMessage("File: " + filename);
        Dialog.addMessage("Auto-detected count: " + autoCount);
        Dialog.addMessage("Check the image window — ROIs are overlaid in yellow.");
        Dialog.addMessage("─────────────────────────────────────────────────");
        Dialog.addChoice("Action", newArray(
            "Accept (" + autoCount + ")",
            "Re-run with different max size",
            "Enter count manually",
            "Flag for review (save auto count)",
            "Skip (do not save)"
        ), "Accept (" + autoCount + ")");
        Dialog.addNumber("Max particle size (pixels) - current: " + MAX_SIZE + ":", MAX_SIZE);
        Dialog.addNumber("Manual count (if entering manually):", autoCount);
        Dialog.show();

        action = Dialog.getChoice();
        newMaxSize = Dialog.getNumber();
        manualCount = Dialog.getNumber();

        if (action == "Accept (" + autoCount + ")") {
            finalCount = autoCount;
            notes = "auto";
            counting = false;

        } else if (action == "Re-run with different max size") {
            MAX_SIZE = newMaxSize;
            // Remove previous ROI overlay and re-run
            roiManager("reset");
            run("Clear Results");
            // Revert image to remove previous overlay
            selectWindow(originalTitle);
            run("Revert");
            run("Grays");
            run("RGB Color");
            autoCount = runDetection(originalTitle);

        } else if (action == "Enter count manually") {
            finalCount = manualCount;
            notes = "manual";
            counting = false;

        } else if (action == "Flag for review (save auto count)") {
            finalCount = autoCount;
            notes = "flagged_for_review";
            counting = false;

        } else if (action == "Skip (do not save)") {
            finalCount = -1;
            counting = false;
        }
    }

    // Clean up
    roiManager("reset");
    run("Clear Results");
    if (isOpen(originalTitle)) {
        selectWindow(originalTitle);
        close();
    }

    // Save result
    if (finalCount >= 0) {
        appendLine(outputCSV, filename + "," + finalCount + "," + notes);
        processedFiles = processedFiles + filename;
    }
}

showMessage("Session Complete", "Finished!\nResults saved to:\n" + outputCSV);

// ============================================================
// HELPER FUNCTIONS
// ============================================================

function runDetection(title) {
    selectWindow(title);

    // Duplicate for thresholding - don't alter the original
    run("Duplicate...", "title=threshold_copy");
    selectWindow("threshold_copy");
    run("8-bit");
    setAutoThreshold("RenyiEntropy dark");
    run("Convert to Mask");

    // Analyze particles - results go to ROI Manager
    run("Analyze Particles...", "size=" + MIN_SIZE + "-" + MAX_SIZE + " circularity=0.00-1.00 show=Nothing display clear add");
    count = nResults();

    // Close threshold copy
    selectWindow("threshold_copy");
    close();

    // Overlay ROIs onto the original image in yellow
    selectWindow(title);
    roiManager("Show All without labels");
    roiManager("Set Color", "yellow");
    roiManager("Set Line Width", 1);
    run("Flatten");
    flatTitle = getTitle();

    // Close the flattened copy - we want the live overlay on original
    // Actually keep flattened for display and close it after
    selectWindow(flatTitle);
    close();

    // Show ROIs live on original
    selectWindow(title);
    roiManager("Show All without labels");

    return count;
}

function appendLine(csvPath, line) {
    existing = File.openAsString(csvPath);
    f = File.open(csvPath);
    print(f, existing + line);
    File.close(f);
}

