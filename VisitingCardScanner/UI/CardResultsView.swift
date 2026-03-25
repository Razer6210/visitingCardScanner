import SwiftUI

// MARK: - Main Results View

struct CardResultsView: View {
    let results: [CardProcessingResult]

    var body: some View {
        NavigationView {
            if results.isEmpty {
                EmptyStateView()
            } else if results.count == 1 {
                SingleCardView(result: results[0])
                    .navigationTitle("Card Details")
                    .navigationBarTitleDisplayMode(.large)
            } else {
                MultiCardListView(results: results)
                    .navigationTitle("Scanned Cards (\(results.count))")
                    .navigationBarTitleDisplayMode(.large)
            }
        }
    }
}

// MARK: - Empty State

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "creditcard.viewfinder")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            Text("No cards scanned yet")
                .font(.title3)
                .foregroundColor(.secondary)
        }
    }
}

// MARK: - Multi-Card List

struct MultiCardListView: View {
    let results: [CardProcessingResult]

    var body: some View {
        List(results.indices, id: \.self) { idx in
            NavigationLink(destination: SingleCardView(result: results[idx])) {
                CardListRow(result: results[idx], index: idx + 1)
            }
        }
        .listStyle(.insetGrouped)
    }
}

struct CardListRow: View {
    let result: CardProcessingResult
    let index: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(uiImage: result.originalImage)
                .resizable()
                .scaledToFill()
                .frame(width: 60, height: 38)
                .cornerRadius(4)
                .clipped()

            VStack(alignment: .leading, spacing: 2) {
                Text(result.sellerCard.name ?? "Unknown Name")
                    .font(.headline)
                Text(result.sellerCard.company_name ?? "Unknown Company")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if result.usedLLMFallback {
                Image(systemName: "cpu")
                    .foregroundColor(.orange)
                    .font(.caption)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Single Card Detail View

struct SingleCardView: View {
    let result: CardProcessingResult
    @State private var showRawText = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Card Image Preview
                CardImageHeader(image: result.originalImage, processingTime: result.processingTime, usedLLM: result.usedLLMFallback)

                // Extracted Fields
                LazyVStack(spacing: 0) {
                    // Identity Section
                    SectionHeader(title: "Identity", icon: "person.fill")
                    FieldRow(label: "Name", value: result.sellerCard.name, icon: "person")
                    FieldRow(label: "Company", value: result.sellerCard.company_name, icon: "building.2")
                    FieldRow(label: "Address", value: result.sellerCard.address, icon: "mappin.and.ellipse", multiline: true)

                    // Contact Section
                    SectionHeader(title: "Contact", icon: "phone.fill")
                    if result.sellerCard.phone_numbers.isEmpty {
                        FieldRow(label: "Phone", value: nil, icon: "phone")
                    } else {
                        ForEach(result.sellerCard.phone_numbers, id: \.self) { phone in
                            FieldRow(label: "Phone", value: phone, icon: "phone", tappable: .phone(phone))
                        }
                    }
                    if result.sellerCard.emails.isEmpty {
                        FieldRow(label: "Email", value: nil, icon: "envelope")
                    } else {
                        ForEach(result.sellerCard.emails, id: \.self) { email in
                            FieldRow(label: "Email", value: email, icon: "envelope", tappable: .email(email))
                        }
                    }
                    FieldRow(label: "Website", value: result.sellerCard.website, icon: "globe", tappable: result.sellerCard.website.map { .url($0) })

                    // Tax / Legal Section
                    SectionHeader(title: "Tax & Legal IDs", icon: "doc.text.fill")
                    FieldRow(label: "GSTIN", value: result.sellerCard.gstin, icon: "indianrupeesign.circle", monospace: true)
                    FieldRow(label: "PAN", value: result.sellerCard.pan, icon: "doc.badge.gearshape", monospace: true)
                    FieldRow(label: "TAN", value: result.sellerCard.tan, icon: "doc.badge.gearshape", monospace: true)
                    FieldRow(label: "CIN / LLPIN", value: result.sellerCard.cin_llpin, icon: "building.columns", monospace: true)
                    FieldRow(label: "IEC", value: result.sellerCard.iec, icon: "shippingbox", monospace: true)
                }
                .background(Color(.systemBackground))
                .cornerRadius(12)
                .padding(.horizontal, 16)
                .padding(.top, 16)

                // Debug: Raw OCR Text
                Button(action: { showRawText.toggle() }) {
                    Label(showRawText ? "Hide OCR Text" : "Show Raw OCR Text", systemImage: "text.magnifyingglass")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.top, 12)

                if showRawText {
                    Text(result.rawOCRText)
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .background(Color(.secondarySystemBackground))
                        .cornerRadius(8)
                        .padding(.horizontal, 16)
                }

                Spacer(minLength: 32)
            }
        }
        .background(Color(.systemGroupedBackground))
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ShareButton(card: result.sellerCard)
            }
        }
    }
}

// MARK: - Card Image Header

struct CardImageHeader: View {
    let image: UIImage
    let processingTime: TimeInterval
    let usedLLM: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 200)
                .cornerRadius(12)
                .shadow(radius: 4)
                .padding(.horizontal, 16)
                .padding(.top, 16)

            HStack(spacing: 6) {
                Label(String(format: "%.2fs", processingTime), systemImage: "clock")
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.ultraThinMaterial)
                    .cornerRadius(20)

                if usedLLM {
                    Label("AI Enhanced", systemImage: "cpu")
                        .font(.caption2)
                        .foregroundColor(.orange)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(.ultraThinMaterial)
                        .cornerRadius(20)
                }
            }
            .padding(20)
        }
    }
}

// MARK: - Section Header

struct SectionHeader: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.accentColor)
            Text(title.uppercased())
                .font(.caption)
                .fontWeight(.semibold)
                .foregroundColor(.secondary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 6)
    }
}

// MARK: - Field Row

enum TappableAction {
    case phone(String)
    case email(String)
    case url(String)
}

struct FieldRow: View {
    let label: String
    let value: String?
    let icon: String
    var monospace: Bool = false
    var multiline: Bool = false
    var tappable: TappableAction? = nil

    private var displayValue: String {
        value ?? "Not Found"
    }

    private var isFound: Bool { value != nil }

    var body: some View {
        HStack(alignment: multiline ? .top : .center, spacing: 12) {
            Image(systemName: icon)
                .frame(width: 20)
                .foregroundColor(isFound ? .accentColor : Color(.tertiaryLabel))

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)

                if let action = tappable, isFound {
                    Button(action: { handleTap(action) }) {
                        Text(displayValue)
                            .font(monospace ? .system(.subheadline, design: .monospaced) : .subheadline)
                            .foregroundColor(.accentColor)
                            .multilineTextAlignment(multiline ? .leading : .trailing)
                            .lineLimit(multiline ? nil : 1)
                    }
                } else {
                    Text(displayValue)
                        .font(monospace ? .system(.subheadline, design: .monospaced) : .subheadline)
                        .foregroundColor(isFound ? .primary : Color(.tertiaryLabel))
                        .italic(!isFound)
                        .multilineTextAlignment(multiline ? .leading : .trailing)
                        .lineLimit(multiline ? nil : 2)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(.systemBackground))
        .overlay(
            Divider()
                .padding(.leading, 48),
            alignment: .bottom
        )
    }

    private func handleTap(_ action: TappableAction) {
        switch action {
        case .phone(let number):
            if let url = URL(string: "tel://\(number.filter { $0.isNumber || $0 == "+" })") {
                UIApplication.shared.open(url)
            }
        case .email(let email):
            if let url = URL(string: "mailto:\(email)") {
                UIApplication.shared.open(url)
            }
        case .url(let urlString):
            if let url = URL(string: urlString) {
                UIApplication.shared.open(url)
            }
        }
    }
}

// MARK: - Share Button

struct ShareButton: View {
    let card: SellerCard

    var body: some View {
        Button(action: share) {
            Image(systemName: "square.and.arrow.up")
        }
    }

    private func share() {
        guard let data = try? JSONEncoder().encode(card),
              let json = String(data: data, encoding: .utf8) else { return }
        let vc = UIActivityViewController(activityItems: [json], applicationActivities: nil)
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController?
            .present(vc, animated: true)
    }
}

// MARK: - Preview Provider

#if DEBUG
struct CardResultsView_Previews: PreviewProvider {
    static var previews: some View {
        CardResultsView(results: [MockData.sampleResult])
    }
}
#endif
