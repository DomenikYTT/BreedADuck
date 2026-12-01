local Portrait = {}

function Portrait.image(userId: number?): string
    if not userId or userId <= 0 then return "" end
    return ("rbxthumb://type=AvatarHeadShot&id=%d&w=420&h=420"):format(userId)
end

function Portrait.style(image: ImageLabel, thickness: number?)
    image.ScaleType = Enum.ScaleType.Crop
    image.BackgroundColor3 = Color3.fromRGB(141, 196, 184)
    image.BackgroundTransparency = 0
    image.BorderSizePixel = 0
    local corner = image:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0.5, 0)
    corner.Parent = image

    local rim = image:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
    rim.Name = "PortraitRim"
    rim.Color = Color3.new(1, 1, 1)
    rim.Thickness = thickness or 2
    rim.Parent = image
    local finish = rim:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
    finish.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 243, 197)),
        ColorSequenceKeypoint.new(0.48, Color3.fromRGB(247, 196, 98)),
        ColorSequenceKeypoint.new(0.52, Color3.fromRGB(100, 180, 164)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(34, 95, 93)),
    })
    finish.Rotation = 55
    finish.Parent = rim
end

return Portrait