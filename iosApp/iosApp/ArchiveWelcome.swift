import SwiftUI
import ComposeApp

struct ArchiveWelcome: View {
    @ObservedObject var diary: Diary
    @State private var advanced = false
    private var bridge: ArchiveBridge { diary.bridge }

    var body: some View {
        GeometryReader { frame in
            ScrollView {
                VStack(spacing: 18) {
                    Button { advanced = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "location")
                            Text(bridge.regionName)
                            Image(systemName: "chevron.down").font(.caption)
                        }.padding(.horizontal, 18).frame(minHeight: 44).archiveGlass()
                    }.disabled(bridge.authenticating)
                    Spacer(minLength: 30)
                    Image(systemName: "books.vertical")
                        .font(.system(size: 48, weight: .light))
                        .frame(width: 100, height: 100).archiveGlass()
                        .accessibilityHidden(true)
                    Text("archivemesh").font(.system(.largeTitle, design: .serif).weight(.medium))
                        .minimumScaleFactor(0.65).lineLimit(1)
                    Text("Школьный дневник").foregroundColor(.secondary)
                    Spacer(minLength: 40)
                    if bridge.signInFailed {
                        Text("Вход не завершён. Попробуй ещё раз или выбери другой способ.")
                            .multilineTextAlignment(.center).font(.subheadline)
                    }
                    if bridge.authenticating {
                        ProgressView("Ожидание входа")
                        Button("Отменить") { bridge.abortSignIn() }.frame(minHeight: 44)
                    } else {
                        Button {
                            if bridge.webProvider { advanced = true } else { bridge.signIn() }
                        } label: {
                            Text(bridge.useMosRu ? "Войти через mos.ru" : "Войти через Госуслуги")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 56)
                                .foregroundColor(.black).background(.white, in: Capsule())
                        }
                        Button { advanced = true } label: {
                            Text("Другие способы входа").frame(maxWidth: .infinity, minHeight: 52).archiveGlass()
                        }
                        Button(bridge.hasSession ? "Вернуться к расписанию" : "Демо-режим") {
                            diary.open("SCHEDULE")
                        }.frame(minHeight: 44).accessibilityIdentifier("diary.demo")
                    }
                }
                .padding(24).frame(maxWidth: 480).frame(maxWidth: .infinity, minHeight: frame.size.height)
            }
        }
        .background(Color.black.ignoresSafeArea()).foregroundColor(.white).buttonStyle(.plain)
        .fullScreenCover(isPresented: $advanced) {
            VStack(spacing: 0) {
                HStack {
                    Button("Назад") { advanced = false }.padding(.horizontal).frame(minHeight: 44)
                    Spacer()
                }.tint(.white)
                ComposeView(bridge: bridge).ignoresSafeArea(edges: .bottom)
            }.background(Color.black.ignoresSafeArea())
        }
    }
}
