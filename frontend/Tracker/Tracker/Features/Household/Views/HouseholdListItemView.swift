//
//  HouseholdListItemView.swift
//  Tracker
//
//  Created by Dancs Bertalan on 2026. 11. 17..
//

import SwiftUI

struct HouseholdListItemView: View {
    let household: HouseholdSummaryResponse
    private static let maxAvatars = 5
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                HStack {
                    Text(household.name)
                        .font(.title2.bold())
                        .lineLimit(2)
                    
                    Spacer(minLength: 0)
                }
                
                Text("\(household.members.count) members")
                    .font(.subheadline)
                
                // A row of every member overflows the card in big households, so only the first few are drawn.
                HStack {
                    ForEach(household.members.prefix(Self.maxAvatars)) { member in
                        AvatarView(firstName: member.firstName, lastName: member.lastName, imageURL: member.profileImageUrl, userID: member.userId, size: 32)
                    }
                    if household.members.count > Self.maxAvatars {
                        Text("+\(household.members.count - Self.maxAvatars)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)

        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: Theme.CornerRadius.xl))
    }
}

#Preview {
    HouseholdListItemView(household: PreviewHouseholdRepository.mockedData[0])
}
