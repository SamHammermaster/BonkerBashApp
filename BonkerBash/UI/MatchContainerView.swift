import SwiftUI

struct MatchContainerView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topLeading) {
            ArenaSKView()
                .ignoresSafeArea()

            Button {
                dismiss()
            } label: {
                Text("HOME")
                    .font(.bbDisplay(14))
                    .foregroundStyle(Color.bbText)
                    .padding(.horizontal, 14)
                    .frame(minHeight: BBMetrics.minTouch)
                    .background(Color.bbNavy.opacity(0.88))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.bbEspressoInk, lineWidth: 2)
                    )
            }
            .buttonStyle(.plain)
            .padding(.leading, BBMetrics.screenPadding)
            .safeAreaPadding(.top, 8)
            .accessibilityIdentifier("matchHomeButton")
        }
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}

#Preview {
    MatchContainerView()
}
