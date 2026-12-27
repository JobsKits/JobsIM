//
//  UIDocumentPickerViewController+Make.swift
//  JobsIM
//
//  Created by Jobs on 2026年11月14日，星期六.
//

import UIKit
import UniformTypeIdentifiers

extension UIDocumentPickerViewController {

    static func make() -> UIDocumentPickerViewController {
        return makeOpening([.item])
    }

    static func makeImages() -> UIDocumentPickerViewController {
        return makeOpening([.jpeg,
                            .png])
    }

    static func makeAvatarImages(delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = makeOpening([.jpeg,
                                  .png,
                                  .gif])
        picker.delegate = delegate
        return picker
    }

    static func makeExporting(
        _ file: URL,
        delegate: UIDocumentPickerDelegate
    )
        -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forExporting: [file],
                                                    asCopy: true)
        picker.delegate = delegate
        return picker
    }

    static func makeImporting(delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = make()
        picker.delegate = delegate
        return picker
    }

    static func makeDeploymentAddress(delegate: UIDocumentPickerDelegate) -> UIDocumentPickerViewController {
        let picker = makeOpening([.json])
        picker.delegate = delegate
        return picker
    }

    private static func makeOpening(_ types: [UTType]) -> UIDocumentPickerViewController {
        return UIDocumentPickerViewController(forOpeningContentTypes: types,
                                              asCopy: true)
    }
}
