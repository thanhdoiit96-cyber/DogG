# DogG • Khe Gió 2.6.5

Game bắn súng low poly trên Windows 64-bit. Giải nén **DogG-Online-Windows.zip** và mở **DogG.exe**. Nếu đang ở thư mục dự án, dùng **build/DogG/DogG.exe**. Bản chơi độc lập, không cần cài Godot hay đăng nhập Cloudflare.

## Cập nhật game

**Bản 2.6.5** cập nhật bot trong trận thường và đồng bộ vòng bo ngẫu nhiên giữa máy chủ, bản đồ và cảnh 3D.

**Bản 2.6.0** thêm bạn bè, lời mời vào đội, nhường quyền đội trưởng và chủ phòng, kiểm tra sẵn sàng trước khi tìm trận thường và khoảng cách đến đồng đội theo mét. Nhạc nền chỉ phát trong sảnh. Vào **Cài đặt → Nhạc nền sảnh** để chỉnh âm lượng hoặc kéo về 0 để tắt.

**Bản 2.5.2** hiển thị đồng đội bằng chấm màu trên bản đồ nhỏ và bản đồ mở bằng **M**. Màu của mỗi người trùng với danh sách đội và ping. Khi các biểu tượng chồng lên nhau, một nét ngắn nối chấm với vị trí thật. Dấu cộng đỏ trong vòng màu cho biết ai đang cần cứu.

**Bản 2.5.1** bổ sung động tác ngã, bò khi bị thương và chuyển tư thế sau khi được cứu cho cả nhân vật của bạn và người chơi khác.

Xem phiên bản đang chạy trong sảnh. Nếu bạn thay tệp game trong lúc bản cũ vẫn mở, hãy thoát hẳn game rồi mở lại **DogG.exe**. Khi cập nhật ngay trong game, số phiên bản trong thuộc tính tệp EXE có thể vẫn là phiên bản cài đặt ban đầu.

Từ bản 2.5.0, Red Mesa đổi tên thành **DogG**. Tài khoản, XP, cài đặt và lịch sử trên cùng máy được giữ nguyên. Bạn có thể tiếp tục mở tệp RedMesa.exe sau khi cập nhật trong game. Muốn có biểu tượng DogG ngoài Windows và ảnh khởi động mới ngay từ lúc chạy tệp, hãy dùng bản ZIP đầy đủ.

**Từ 2.2.0, cần kết nối mạng khi vào sảnh để kiểm tra phiên bản trước khi chơi**, kể cả chơi đơn và sân tập. Nếu máy chủ có bản mới, các nút chơi sẽ khóa cho đến khi bạn cập nhật và mở lại game. Chơi đơn và sân tập chạy trên máy sau khi kiểm tra thành công.

Từ bản Windows 2.1.1, game tự kiểm tra phiên bản khi mở màn hình chính. Nếu bạn đang dùng bản cũ chưa có nút kiểm tra, hãy giải nén bản mới một lần rồi mở **DogG.exe** trong thư mục mới. Bạn có thể giữ nguyên lối tắt đến tệp này cho những lần cập nhật sau.

1. Khi góc trên bên phải hiện bản mới và dung lượng, chọn **Cập nhật**. Game chỉ tải gói dữ liệu và mã trò chơi.
2. Khi tải xong, bấm **Mở lại game**. Bạn cũng có thể đóng game và mở lại sau. Game không tự khởi động lại giữa trận.
3. Nếu mất kết nối, kết nối lại rồi bấm **Thử lại**. Muốn kiểm tra lại thủ công, bấm **Kiểm tra** ở màn hình nhập tên.

Game xác minh chữ ký và nội dung gói trước khi nạp. Bản cập nhật chỉ trở thành bản mặc định sau khi mở được sảnh. Nếu gặp sự cố khi khởi động, mở lại game. Có thể bỏ qua các gói đã tải bằng lệnh `.\DogG.exe -- --safe-mode` trong PowerShell tại thư mục game. Dữ liệu cập nhật nằm tại `%APPDATA%\Godot\app_userdata\Red Mesa\updates-g47` và được dùng chung cho các bản tương thích của cùng tài khoản Windows.

## Chơi online

**Ghi nhớ đăng nhập** được bật sẵn trên Windows. Bỏ chọn trước khi đăng nhập hoặc đăng ký nếu dùng máy chung. Game lưu mã phiên trong 30 ngày, được Windows bảo vệ theo tài khoản người dùng. Game không lưu mật khẩu. Mở lại game sẽ tự vào sảnh sau khi kiểm tra phiên bản. Khi muốn đổi tài khoản, hãy rời đội rồi chọn **Đăng xuất**. Đăng nhập bằng mật khẩu trên máy khác sẽ thay thế phiên đã lưu. Chế độ khách không lưu phiên đăng nhập.

Tất cả người chơi cần dùng bản mới hỗ trợ giao thức v4. Đấu thường và custom đều giới hạn **10 đội, 1–3 người mỗi đội, tối đa 30 người**. Đội cuối cùng còn người sống giành chiến thắng.

1. Chọn **Đăng ký** để tạo tài khoản bằng tên 3–16 ký tự gồm chữ cái tiếng Anh, số hoặc dấu gạch dưới và mật khẩu 8–96 ký tự. Tên không phân biệt chữ hoa và chữ thường. Dùng **Đăng nhập** khi quay lại. Chưa hỗ trợ khôi phục mật khẩu. **Chơi khách** cho phép vào trận ngay, tên trong đội có dấu · ở đầu và không tích lũy XP.
2. Bạn có sẵn một mã đội khi đăng nhập. Chọn **Tạo đội** khi đang một mình để lấy mã mới. Mời người chơi từ bảng bạn bè hoặc gửi **Mã đội** cho họ nhập ở ô **Vào đội**. Nếu có từ hai người, tất cả thành viên kể cả đội trưởng cần bấm **Sẵn sàng** trước khi đội trưởng chọn **Tìm trận thường**. Khi chơi một mình bạn có thể tìm ngay. Hai đội đầu tiên mở sảnh chờ 15 giây. Các đội khác có thể được ghép vào cho tới khi đủ 10 đội hoặc máy bay cất cánh.
3. Chọn **Tạo custom**, đặt mật khẩu phòng nếu muốn và bấm **Tạo phòng**. Phòng xuất hiện trong **Danh sách phòng** cùng mã, chủ phòng, số người hiện có trên 30 và trạng thái khóa. Đội trưởng khác có thể bấm **Vào** hoặc nhập mã phòng. Với phòng khóa, nhập mật khẩu rồi bấm **Vào phòng**. Người biết mã tổ đội cũng phải qua bước kiểm tra mật khẩu khi đội đã ở trong phòng.
4. Trong phòng custom, bấm một vị trí trống để chuyển vào đội mình chọn. Nhập tin nhắn rồi nhấn **Enter** hoặc **Gửi** để cả phòng cùng đọc. Mỗi tin tối đa 160 ký tự. Người vào sau không thấy tin cũ. Chat chỉ hiển thị trong phòng và được xóa khi rời phòng hoặc bắt đầu trận. Khi có ít nhất hai đội, chủ phòng bấm **Bắt đầu** để chốt danh sách. Sau trận, mọi người về tổ đội ban đầu. Trong sảnh chờ, có thể chạy, xem tuyến bay và đánh dấu điểm đáp. Từ khi máy bay cất cánh, chỉ người đã có mặt trong trận mới được kết nối lại.
5. Nhấn **M** để mở bản đồ. **Chuột trái** đặt hoặc dời ping, **chuột phải** xóa ping của bạn. Mỗi thành viên có một màu. Chỉ bạn và đồng đội thấy điểm đánh dấu trên bản đồ, bản đồ nhỏ và trong cảnh 3D. Nhấn **M** hoặc **Esc** để đóng bản đồ.
6. Trong 12 giây bay, nhấn **Space** để nhảy. Nếu đang xem bản đồ, đóng bản đồ trước. Cuối tuyến, game tự thả những người còn trên máy bay và hướng dù của từng đội tới các vị trí khác nhau cho đến khi bạn tự lái. Dù tự bung, dùng **WASD** và chuột để lái. Từ khi chạm đất, nhấn **F** nhặt đồ, **Tab** để chọn đồ. Tên màu xanh là đồng đội. Đạn và lựu đạn không gây sát thương cho đồng đội.
7. Khi hạ đối thủ, đến gần hòm mang tên họ. Nhấn **F** hoặc **Tab** để mở hòm. Bấm khẩu súng muốn lấy để đưa vào ô trống và cầm ngay. Nếu đã đầy ô, kéo khẩu đó vào ô **1**, **2** hoặc **3** để thay súng. Khẩu cũ rơi xuống đất. Nhấn **Q** hoặc bấm nút cạnh tên hòm để chuyển giữa các hòm gần bạn và mặt đất. Đóng kho bằng **Tab** để tiếp tục chiến đấu. Mũ và giáp giữ độ bền sau đòn cuối, món đã vỡ không xuất hiện. Súng giữ đạn đã nạp, chế độ bắn và phụ kiện. Phụ kiện trùng với món đã mang sẽ rơi cạnh bạn. Đạn dự trữ, thuốc và vật phẩm rời giữ số lượng còn lại. Chỉ đội đối phương của người bị hạ mới nhặt được hòm. Đội thắng có thêm **45 giây** để nhặt đồ sau lần hạ cuối. Trang bị không chuyển sang trận mới.
8. Trận online vẫn chạy khi mở kho, bản đồ hoặc menu. Nhấn **Esc** rồi **X** để rời trận. Khi chiến thắng, bạn có 45 giây nhặt đồ, hoặc nhấn **Enter** để xem bảng kết quả ngay. Từ bảng kết quả, nhấn **Enter** để về sảnh. Đội giữ mã và thành viên. Đội trưởng có thể tìm trận tiếp khi mọi người đã về.
9. Khi mạng gián đoạn, giữ game mở. Game tự thử kết nối lại trong 30 giây. Nhân vật vẫn có thể bị hạ. Đóng game, hết hạn giữ chỗ hoặc máy chủ khởi động lại có thể làm mất chỗ trong trận. Ghi nhớ đăng nhập chỉ khôi phục tài khoản ở sảnh.

## Bạn bè và tổ đội

- Sau khi đăng nhập, nhập tên tài khoản ở bảng **Bạn bè** rồi chọn **Kết bạn**. Người nhận mở **Lời mời** và chọn **Đồng ý** hoặc **Từ chối**. Yêu cầu vẫn được lưu khi người nhận ngoại tuyến. Vào **Đã gửi** để thu hồi. Mỗi tài khoản có tối đa 64 bạn.
- **Online** là đang ở sảnh, **In-game** là đang trong trận online, **Offline** là không kết nối. Đội trưởng có thể chọn **Mời đội** bên cạnh tên bạn bè hoặc nhập tên tài khoản rồi chọn **Mời vào đội**. Người nhận có 60 giây để chọn **Vào đội** hoặc **Từ chối**. Khách có thể tham gia bằng mã đội.
- **Rời đội** đưa bạn về đội riêng. Đội trưởng bấm **Nhường** cạnh tên người nhận để chuyển quyền. Đổi thành viên, đổi đội trưởng hoặc hủy tìm trận sẽ đặt lại trạng thái sẵn sàng. Trong phòng custom, chủ phòng có thể chọn **Nhường chủ** cạnh đồng đội hoặc đội trưởng khác. Phòng custom vẫn dùng nút **Bắt đầu** riêng.
- Trong trận, bảng đội bên trái hiển thị màu, tên, máu và khoảng cách theo mét kể cả khi đồng đội ở sau lưng. Khi nhìn về phía họ, khoảng cách cũng hiện trên đầu nhân vật.

## Cứu đồng đội trong trận thường và custom

Khi hết máu mà vẫn còn đồng đội có thể cứu, bạn có tối đa **45 giây** để bò bằng **WASD**. Bạn vẫn có thể bị kết liễu và không thể chiến đấu, dùng thuốc hoặc nhặt đồ. Dấu cộng đỏ trên bản đồ chỉ vị trí đồng đội cần cứu.

Đến cách đồng đội tối đa **2,8 m**, không có tường chắn, đứng yên và **giữ F trong 6 giây**. Đồng đội sẽ đứng dậy với **30 HP**. Thả F, di chuyển ra xa hoặc một trong hai người chịu sát thương sẽ ngắt quá trình cứu. Khi cả đội đều gục, đội bị loại. Nếu đội thắng, đồng đội đang chờ cứu tự hồi tỉnh.

## Bản đồ Khe Gió online

Viền xanh quanh bản đồ khi mới vào trận cho biết toàn bộ khu vực đang an toàn. Vòng xanh ban đầu có bán kính **850 m**, phủ cả bốn góc bản đồ 1,2 × 1,2 km. Vòng trắng chỉ đích kế tiếp. Khi thu, cả tâm và bán kính vòng xanh thay đổi dần. Mỗi vòng trắng nằm trọn trong vòng trước. Máy chủ chốt lịch lúc cất cánh và giữ nguyên khi số người còn sống thay đổi hoặc khi kết nối lại.

Lần thu đầu bắt đầu sau 65–95 giây kể từ khi cất cánh, tùy số người tham gia kể cả bot. Mỗi lần thu kéo dài 66 giây, cách nhau 18 giây. Sau sáu lần thu, vùng an toàn còn bán kính 18 m. Lần thứ bảy khép hẳn vòng bo. Ngoài bo mất 1, 2, 3, 4, 5, 7 rồi 10 HP mỗi giây. Bộ đếm **Còn sống** tính cả người đang chờ cứu.

### Bot trong trận thường

Nếu chỉ có một đội tìm trận, sau 60 giây máy chủ mở sảnh chờ 15 giây. Khi đội đầu tiên đã chờ tổng cộng ít nhất 60 giây tại thời điểm cất cánh, bot lấp chỗ trống cho đủ 10 đội, mỗi đội 3 thành viên. Bot có tên BOT-xx. Trận ghép nhanh trước mốc này và phòng custom chỉ có người chơi. Máy chủ không thêm bot giữa trận.

Bot nhảy dù theo đội, nhặt súng, đạn và giáp trên bản đồ, tìm đồng đội, ưu tiên vào bo và cứu người bị hạ khi có thể. Bot kiểm tra tầm nhìn qua địa hình, vật cản và khói, tìm đến khu vực có tiếng súng, bắn từng loạt và tìm chỗ nấp khi bị thương. Đường đi dùng dữ liệu độ cao và hộp va chạm tĩnh của Khe Gió. Bot có thể bị kẹt ở cửa hẹp hoặc cụm vật cản phức tạp.

## Thành tích và cài đặt

- Tài khoản được cộng 10 XP mỗi lần hạ gục, 5 XP mỗi lần hỗ trợ và 30 XP nếu thắng trận thường. Cần ở lại đến khi máy chủ công bố kết quả. **Trận custom không cộng XP, số trận hay số trận thắng vào tài khoản.** Dòng Custom trong lịch sử là bản ghi trên máy.

- Trong trận, số hạ gục và hỗ trợ nằm bên trái. Dưới bản đồ nhỏ có **5 thông báo gần nhất**, mỗi lượt một dòng. Nhấn **L** để xem hoặc thu gọn nhật ký của trận, **PgUp / PgDn** để chuyển trang.
- Chỉ ghi nhận hạ gục khi đối thủ bị loại. Nếu đối thủ bị thương rồi bị loại trước khi được cứu, người đánh gục họ được tính điểm khi vẫn còn trong trận. Đồng đội khác gây sát thương trong 15 giây trước khi đối thủ bị loại được tính hỗ trợ.
- Bảng kết quả hiển thị thời lượng, số hạ gục, hỗ trợ và sát thương thực tế của từng thành viên. **Lịch sử trận** ở sảnh lưu tối đa 50 trận online gần nhất theo tên trên máy này. Nếu về sảnh sớm, lịch sử ghi nhận tình trạng lúc rời trận. Hai người dùng cùng tên trên cùng hồ sơ Windows sẽ dùng chung lịch sử.
- Mở **Cài đặt** từ sảnh hoặc nhấn **Esc** rồi **O** trong trận. Có thể chỉnh âm lượng, độ nhạy chuột, toàn màn hình, đồng bộ dọc, khử răng cưa và thông báo hạ gục. Lựa chọn và lịch sử được lưu trong `user://preferences.cfg`.

## Trang bị đầu trận

Mỗi trận sinh tồn online hoặc chơi đơn đều bắt đầu với **một chảo** ở phím **6**. Hai ô súng chính (**1**, **2**), ô súng lục (**3**), ô mũ, giáp và ba lô đều trống. Bạn phải tự nhặt súng, đạn và trang bị sau khi đáp xuống. Sân tập có sẵn trang bị để thử súng.

Bạn có **4 ô vật phẩm** khi chưa đeo ba lô. Ba lô cấp 1, 2 và 3 nâng tổng số ô lên **8, 12 và 16**. Đạn cùng cỡ hoặc đồ dự trữ cùng loại dùng chung một ô. Mỗi phụ kiện rời hoặc gói tiếp tế chưa mở chiếm một ô. Trang bị đang đeo, phụ kiện đã lắp và đạn trong súng không chiếm ô vật phẩm. Nếu hết ô, vật phẩm mới vẫn ở trong hòm. Kéo đồ không cần ra ngoài kho để bỏ bớt.

## Súng và hòm tiếp tế

Trong sinh tồn online và chơi đơn, 20 mẫu súng thường xuất hiện trên bản đồ. Hòm thả dù là nguồn duy nhất sinh ra **AWM, Barrett M82, Mk 14, M24, SVD**, mũ chiến thuật, giáp đặc nhiệm, ba lô cấp 3, kính 6×, giảm thanh, túi y tế đôi và gói 60 viên. Người chơi có thể thả lại vật phẩm đã nhặt. Mỗi hòm có một khẩu hiếm cùng đạn đúng cỡ. Hòm đầu bắt đầu rơi sau 35 giây (tính từ lúc máy bay xuất phát trong trận online), mất khoảng 13 giây để chạm đất. Chấm đỏ trên bản đồ chỉ vị trí hòm.

Âm thanh súng được tổng hợp ở 44,1 kHz, gồm tiếng nổ đầu nòng, âm trầm, chuyển động cơ khí và phản xạ. Có sáu kiểu tiếng cho súng trường, SMG, súng lục, shotgun, bắn tỉa và giảm thanh. Vệt đạn, tia lửa và thời gian hiển thị đều giảm. Tốc độ đạn và trọng lực vẫn giữ nguyên.

## Sinh tồn một người tại Khe Gió

Bản đồ rộng 1,2 × 1,2 km có 10 khu vực, 50 căn nhà có thể vào, rừng, đồi, trạm phát sóng, chợ, nông trại, kho hàng và ba cầu qua sông. Lội nước làm chậm bước chạy. Có 30 vị trí xuất phát, mỗi khu ba vị trí. Chọn **Chơi đơn** để chơi ngoại tuyến.

1. Bạn bắt đầu ở Chợ Đồi với chảo. Nhấn **F** nhặt M4A1 hoặc **Tab** để xem đồ gần mình. Có 130 cụm, mỗi cụm gồm súng, đạn tương thích, trang bị, phụ kiện và một món tiêu hao. Mỗi điểm xuất phát còn có một lon nước tăng lực và một vũ khí cận chiến, tổng cộng 710 món hoặc chồng đồ trên mặt đất.
2. Bấm vào súng hoặc kéo súng từ **Gần đây** sang ô tương ứng. Cả ô 1 và 2 đều nhận súng trường, SMG, súng bắn tỉa hoặc shotgun, kể cả hai khẩu cùng loại. Ô 3 chỉ nhận súng lục. Bấm nhặt để ưu tiên ô trống, sau đó là ô đang chọn. Kéo trực tiếp từ mặt đất vào ô để chỉ định khẩu cần thay. Kéo ảnh súng chính lên ô chính còn lại để chuyển hoặc đổi chỗ. Phím 1 và 2 theo thứ tự mới. Khẩu đang cầm, số đạn, chế độ bắn và phụ kiện đi cùng súng. Khi đổi súng cùng ô, súng cũ rơi xuống cùng lượng đạn đã nạp. Phụ kiện rơi riêng, đạn vượt sức chứa của băng tiêu chuẩn được trả về dự trữ hoặc rơi xuống đất nếu hết chỗ.
3. Nhấn **M** để xem bản đồ. Mũi tên vàng là vị trí và hướng nhìn. Vòng trắng là đích kế tiếp. Biên xanh đánh dấu vùng an toàn hiện tại. Ngoài vùng này, bạn mất từ 1 đến 10 HP mỗi giây tùy giai đoạn. Sau 7 lần thu, hãy đứng trong vòng cuối bán kính 14 m để thắng. Bản đồ vẫn chạy đồng hồ, kho đồ và danh mục F3 tạm dừng ván.
4. Sau 35 giây, hòm tiếp tế bắt đầu rơi. Tìm ô đỏ trên bản đồ. Hòm có súng, đạn và đồ hiếm. Lấy hết đồ để gọi chuyến tiếp theo sau 48 giây.
5. Nhấn **F5** để bắt đầu lại ở một vị trí khác. **F6** chuyển giữa Khe Gió và sân tập, đồng thời kết thúc ván hiện tại.

## Tiếng động, nước tăng lực và cận chiến

- Góc dưới trái hiển thị bán kính ước tính trong không gian trống. Bò khoảng 3,5 m, đi nhẹ 7 m, đi thường 16 m, chạy 32 m, nhảy 20 m và tiếp đất 24–48 m. Lội nước dễ bị nghe thấy hơn. Tiếng súng lục, shotgun và súng trường lần lượt có tầm 120, 185 và 235 m. Giảm thanh đưa tầm nghe của súng trường về khoảng 75 m. Tường và địa hình chắn âm làm bán kính còn 45%.
- Mỗi khu ở Khe Gió có một trạm nghe mô phỏng. Trạm nghe thấy bạn sẽ nháy vòng đỏ trên bản đồ trong hai giây. Bia trong sân tập hiện màu cam khi nghe thấy và có thể bắn trả sớm hơn khi bật F2.
- Bấm **Y** hoặc bấm lon nước trong ba lô để uống trong 1,65 giây. Giữ **Shift + W** để chạy nhanh hơn 18% trong 30 giây. Hiệu ứng không cộng dồn. Bị hủy trước khi uống xong sẽ giữ lại lon.
- **6** chọn vũ khí cận chiến. **Chuột trái** chém ngang và **chuột giữa** đánh nhanh rồi trở lại vũ khí cũ. Bạn có thể nhặt chảo, xà beng hoặc rìu. Món vừa thay sẽ rơi tại chỗ.

## Danh mục mẫu 3D

Nhấn **F3** để xem danh mục. Khi sinh tồn, danh mục ẩn các món dành riêng cho hòm. Để đổi mẫu tự do, vào **Sân tập** từ sảnh rồi mở **F3**. Dùng con lăn hoặc phím mũi tên trái và phải để xem 63 mẫu trên 5 trang. Nhấn **1** hoặc **2** chọn ô súng chính cần thay trong sân tập. Bấm vào một mẫu rồi đóng bảng bằng **F3** hoặc **Esc**. Dấu tích chỉ mẫu đang chọn trong từng nhóm. Trang bị vẫn cần được nhặt và lắp trong kho. Lựa chọn có hiệu lực trong phiên chơi hiện tại.

Mỗi khẩu trong số 25 mẫu súng có tốc độ bắn, cỡ đạn, băng đạn, sát thương và độ giật riêng. Tên gọi dựa trên hình dáng gần nhất của mẫu ngoài đời. Cỡ đạn được gộp theo nhóm để dễ chơi, các chỉ số dùng cho mô phỏng. **F3** hiển thị số viên mỗi phút, sát thương đầu / thân / tay chân và độ giật ngang / dọc bằng miliradian. Với shotgun, sát thương ghi theo từng hạt trong 9 hạt mỗi phát. Trong kho, rê chuột lên thẻ súng để so với súng đang cầm sau khi tính phụ kiện.

Súng cùng cỡ đạn dùng chung dự trữ. Đổi súng trong **F3** sẽ hoàn lại đạn đã nạp rồi nạp cho súng mới từ đúng loại dự trữ. Thùng dấu cộng xanh bổ sung đạn. Gói 60 viên trong hòm thả dù chứa đạn 5,56 mm. Pháo sáng là đạn tập trong bản demo. Lựu đạn cháy và choáng vẫn gây nổ thường. Chân chống dùng ô tay cầm, đèn dùng ô laser. Mẫu cận chiến mặc định là chảo.

## Kho đồ

Nhấn **Tab** để mở kho. **Ba lô** ở giữa có một danh sách cuộn chung cho đạn, vật phẩm rời, lựu đạn và thuốc. **Gần đây** bên trái hiển thị đồ trong tầm nhặt. Bảng bên dưới so sánh món đang trỏ với trang bị hiện tại.

Ba ô cạnh ba lô là mũ, giáp và ba lô đang đeo. Ba thẻ súng bên phải gồm hai súng chính và một súng lục. Các ô phụ kiện có ảnh thu nhỏ khi đã lắp. Ảnh lớn trên mỗi thẻ là mẫu súng cơ bản.

Số đạn trên thẻ súng ghi theo thứ tự **trong súng / dự trữ**. Ví dụ, 30 / 150 nghĩa là đã nạp 30 viên và còn 150 viên để thay đạn. Trong sân tập, tải là số điểm sức chứa vật phẩm chiếm trong ba lô. Gói tiếp tế chưa mở được tính riêng với đạn và thuốc đã chuyển vào dự trữ.

## Thử nhặt đồ và kéo thả trong sân tập

1. Đứng cạnh hòm sọc vàng, bấm **Tab** rồi bấm ba lô cấp 1 trong cột **Gần đây**. Bấm từng món khác hoặc kéo từng món vào ba lô. Mỗi lần chỉ lấy một món hoặc một chồng.
2. Nhấn **F** để lấy món đang trỏ trong **Gần đây**. Khi đóng kho, **F** lấy món hiện trên lời nhắc. Dùng con lăn trên từng danh sách để xem thêm.
3. Kéo ống ngắm 4× lên M4A1. Thử kéo nó lên AA-12 để kiểm tra giới hạn tương thích. Cũng có thể kéo thẻ súng lên phụ kiện. Ô phù hợp sẽ sáng xanh.
4. Chọn súng bằng **1 / 2 / 3** trong kho. Di chuột qua phụ kiện hoặc tên súng để so sánh thông số. Bấm món trong ba lô để trang bị. Bấm món đang dùng để tháo. Kéo phụ kiện sang súng khác để chuyển.
5. Kéo vật phẩm ra ngoài viền đỏ, vào vùng **Vứt đồ** hoặc sang **Gần đây** rồi thả chuột để vứt. Nhấn chuột phải trong lúc kéo để hủy. Đạn dự trữ, lựu đạn và thuốc được thả theo cả chồng. Có thể nhặt lại từng chồng. Đạn đã nạp vẫn ở trong súng.
6. Bấm **Tab** hoặc **Esc** để tiếp tục. Sân tập và đồng hồ thả dù tạm dừng khi mở kho. Ba khẩu súng có sẵn từ đầu. Bạn có thể đổi chỗ súng chính trong cả hai chế độ và vứt súng trong Khe Gió.

## Ba lô và hòm thả dù trong sân tập

Khi chưa đeo ba lô, bạn có 18 điểm sức chứa. Ba lô cấp 1 trong hòm sọc vàng cho 72 điểm. Ba lô cấp 2 trên mặt đất phía trước, lệch trái điểm xuất phát, cho 96 điểm. Ba lô cấp 3 trong hòm thả dù cho 128 điểm. Ba lô mới nhặt sẽ thay ba lô đang đeo nếu chứa được đồ hiện có. Món đang mặc hoặc lắp trên súng không chiếm chỗ. Nếu hết chỗ, thao tác đổi hoặc tháo sẽ bị chặn và vật phẩm được giữ nguyên.

Sau 3 giây chơi, hòm đầu tiên bắt đầu rơi trong khoảng 13 giây. Theo dấu màu vàng và khói cam, tránh đứng ngay dưới hòm. Khi hòm chạm đất, đến gần rồi mở **Tab** để xem ba lô cấp 3, giáp đặc nhiệm, ống ngắm 6×, đạn và thuốc. Bấm gói đạn hoặc túi y tế trong ba lô để chuyển vào dự trữ. Đạn và thuốc đã chuyển vào dự trữ không tính vào tải ba lô.

Sau khi lấy hết đồ, chuyến tiếp theo được lên lịch sau 48 giây ở một vị trí khác. Hòm chỉ chứa những món hiếm chưa có trong kho hoặc trên sân. Nếu không còn món nào có thể bổ sung, chuyến mới chờ đến khi bạn dùng gói thuốc, gói đạn hoặc làm hỏng giáp. **F5** đặt lại sân tập và đồ đạc.

## Mũ, giáp và phụ kiện

Chỉ giữ một mũ, một giáp và một ba lô. Nhặt món khác cùng loại sẽ tự trang bị món mới và thả món cũ xuống đất, kể cả khi đổi xuống cấp thấp hơn. Bấm vào mũ, giáp hoặc ba lô đang đeo để thả xuống đất. Riêng phụ kiện súng sẽ trở về ba lô khi tháo hoặc thay. Mũ và giáp thông thường bị hỏng có thể nhặt lại ở hòm sọc vàng.

| Vị trí | Trường, SMG, bắn tỉa | Shotgun | Súng lục |
|---|---|---|---|
| Ngắm | Chấm đỏ, 2×, 4×, 6× | Chấm đỏ, 2× | Chấm đỏ, 2× |
| Đầu nòng | Bù giật, giảm thanh | Choke | Bù giật |
| Ray dưới | Tay cầm dọc, laser | Laser | Laser |
| Nạp đạn | Băng mở rộng, nạp nhanh | Băng mở rộng, nạp nhanh | Nạp nhanh |
| Báng | Báng ổn định | Báng ổn định | — |

Sau khi gắn băng mở rộng, nhấn **R** để nạp thêm. Tháo băng sẽ trả số viên vượt sức chứa về dự trữ. Mũ chỉ giảm sát thương đầu, giáp bảo vệ thân. Hai chỉ số cạnh thanh máu cho biết độ bền còn lại.

## Ngắm và ném

- **Giữ chuột phải** để ngắm qua vai theo tâm màn hình, thả để trở lại. **Bấm nhanh chuột phải** dưới 0,18 giây để bật hoặc tắt ngắm qua kính. Khi chưa có kính, dùng thước ngắm cơ khí. Bắn bằng chuột trái. Đạn vẫn chịu tác động của trọng lực và vật cản.
- **4** chọn lựu đạn nổ. Giữ chuột trái để chuẩn bị và xem đường ném. Bấm **R** trong lúc giữ để rút chốt và bắt đầu đếm ngược 3,5 giây. Thả chuột trái để vung tay ném. Lựu đạn rời tay sau khoảng 0,18 giây. Nếu hết giờ trước lúc rời tay, nó nổ tại tay. Nếu không bấm R, đồng hồ bắt đầu khi lựu đạn rời tay.
- **5** chọn lựu đạn khói. Giữ rồi thả chuột trái để ném. Khói bắt đầu sau 1,45 giây và tồn tại 30 giây.
- Chuột phải hủy chuẩn bị ném khi chưa rút chốt.

## Thử đường đạn

Nhấn **B** để đổi giữa bắn tự động, loạt ba và từng viên trên súng trường tự động và SMG. So sánh độ giật khi đứng, ngồi và nằm với cùng loại súng. Đạn người chơi bay từ nòng, có thời gian bay và bị kéo xuống bởi trọng lực. Mỗi viên shotgun được tính riêng. Tốc độ và độ rơi trong túi là thông số giả lập cho sân tập. Chế độ bắn trả của bia vẫn dùng cách tính trúng đích đơn giản.

## Điều khiển nhân vật bảo vệ

- Nhấn **C** để ngồi thấp. Dùng **WASD** để đi khom.
- Nhấn **Z** để nằm sấp. Giữ **WASD** để bò tiến, lùi hoặc sang ngang. Thả phím để nằm yên. Giữ chuột phải để ngắm, chuột trái để bắn.
- Nhấn **C** khi nằm để chuyển về ngồi. Nhấn **Space** để đứng lên. Nếu vướng thùng, lùi hoặc dịch người sang chỗ trống trước khi đổi tư thế.
- Giữ **Alt** và di chuột để xem nhân vật từ các góc khác nhau.

## Thử sân tập trong một phút

1. Giữ chuột phải, căn tâm vào vòng đỏ của bia trước mặt và giữ chuột trái. Nhấn **B** để thử loạt ba viên hoặc từng viên.
2. Chạy về phía thùng đơn bên trái. Nhấn **C** để nấp, **Q/E** để nghiêng người. Đứng lên, tiến sát thùng rồi nhấn **Space** để vượt qua.
3. Nhấn **F2** để bia bắn trả. Khi mất máu, nấp sau thùng và nhấn **H**. Nếu bị hạ, nhấn **Enter** để chơi lại.
4. Nhấn **F1** để xem bảng điều khiển và thả chuột. Nhấn **Enter** để quay lại, hoặc **X** để về sảnh khi đang tạm dừng.

## Điều khiển

| Phím | Thao tác |
| --- | --- |
| W A S D, chuột | Di chuyển và xoay hướng |
| Shift, Ctrl, = | Chạy nhanh khi tiến, đi chậm, bật hoặc tắt tự chạy |
| C, Z | Ngồi hoặc nằm. Nhấn lại để đứng |
| Space | Đứng lên nếu đang thấp, nhảy hoặc vượt thùng đơn khi đứng sát và nhìn vào thùng |
| Q, E | Giữ để nghiêng trái hoặc phải |
| Alt, V, T | Giữ để nhìn quanh, đổi góc nhìn thứ nhất/thứ ba, đổi vai |
| Chuột phải | Giữ ngắm vai hoặc bấm nhanh để bật, tắt kính. Đứng yên và giữ thêm Shift để nín thở |
| Chuột trái | Bắn, đánh cận chiến hoặc giữ để chuẩn bị ném rồi thả |
| 1, 2, 3 hoặc cuộn chuột | Hai súng chính tùy chọn, súng lục |
| B, R | Đổi chế độ súng trường hoặc thay đạn |
| 4, 5, G | Chọn lựu đạn nổ, lựu đạn khói hoặc đổi loại |
| Chuột phải khi chuẩn bị ném | Hủy ném trước khi rút chốt. Bấm R khi giữ chuột trái để rút chốt lựu đạn nổ |
| 6, X, chuột giữa | Chọn vũ khí cận chiến, đổi với súng, đánh nhanh |
| M | Mở hoặc đóng bản đồ Khe Gió. Nhấp trái để ping, nhấp phải để xóa. Trong sân tập, đánh nhanh |
| Tab | Mở hoặc đóng kho đồ |
| F | Mở hòm đối thủ ở gần, nhặt đồ dưới đất hoặc tiếp tế tại thùng dấu cộng xanh trong sân tập |
| Q trong kho | Chuyển giữa các hòm đối thủ và danh sách đồ dưới đất |
| H / Y | Dùng túi cứu thương / uống nước tăng lực |
| F1 hoặc Esc | Xem phím, tạm dừng khi chơi ngoại tuyến |
| F2, F5, F6 | Ngoại tuyến • Bật hoặc tắt bia bắn trả, chơi lại, chuyển chế độ |

Thanh xanh biểu thị máu. Thanh vàng biểu thị thể lực. Khói cản tầm nhìn và ngăn bia bắn xuyên đám khói. Bia hồi sinh sau vài giây. Điểm trúng tính theo số phát bắn chạm bia, mỗi lần bóp cò shotgun chỉ tính một phát.

## Phạm vi

Chế độ sinh tồn dùng vòng bo làm thử thách. Sân tập có tám bia, có bia di chuyển và chế độ phản công. Nhảy dù chỉ có ở trận online. Chơi đơn chưa có bot. Chưa có phương tiện tự lái. Nhân vật bảo vệ dùng khung xương 17 khớp và các tư thế điều khiển bằng mã trong Godot. Một số động tác có thể xuyên nhẹ qua trang phục hoặc vật cản khi đứng sát.

## Máy chủ Cloudflare

Máy khách Windows kết nối tới `wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v4`. Kiểm tra HTTP tại [trang trạng thái](https://red-mesa-khe-gio.thanhdoi-it96.workers.dev/health). Đây là dịch vụ WebSocket cho game Windows. Địa chỉ này không chứa bộ cài hay game chạy trong trình duyệt.

Một Durable Object giữ tối đa 96 phiên trong bộ nhớ. Máy chủ đối chiếu phiên bản, giữ chỗ khi mất mạng, quản lý đội, lịch bay, nhặt đồ, trang bị, đạn theo cỡ, giáp, máu, hồi máu, sát thương bo và kết quả. Máy chủ kiểm tra tốc độ di chuyển, nhịp bắn, tầm đạn và vật cản tĩnh. Máy khách vẫn tính đường đạn chi tiết, vùng trúng và chuyển động. Kiểm tra này có giới hạn, nhất là với độ trễ cao, cửa sổ, góc nghiêng và vật cản di động. Tài khoản, XP, số trận và số trận thắng được lưu bằng SQLite của Durable Object `khe-gio-accounts`. Giữ nguyên tên này khi nâng phiên bản để giữ dữ liệu người chơi. Lịch sử chi tiết thuộc máy cục bộ. Triển khai lại Worker có thể ngắt các phiên. Theo dõi mức sử dụng Cloudflare khi có nhiều kết nối.

Sau khi thay đổi địa hình, vị trí vật phẩm hoặc hình va chạm, chạy `godot --headless --path . --script tools/online_map.gd` để cập nhật **server/layout.json** và **server/terrain.json**. Danh mục súng và số phiên bản máy chủ lấy từ **weapons.gd** và **release.txt** qua **server/catalog.js**. Mỗi lần tăng phiên bản cần triển khai cả hai Worker.

Quản trị viên có thể chạy các lệnh sau trong **server/** với Node.js 24. `npm.cmd ci` cài phiên bản Wrangler đã khóa. `npm.cmd test` tạo danh mục súng rồi chạy bài kiểm thử cục bộ. `npm.cmd run dev` chạy Worker thử nghiệm cục bộ. `npm.cmd run deploy` cập nhật Worker thật trên tài khoản Wrangler hiện tại. Khi chuyển miền, cập nhật ENDPOINT trong online.gd và xuất lại game. `node --use-system-ca smoke.js` kiểm tra phòng riêng trực tuyến. `queue-smoke.js` dùng hàng chờ thật nên chỉ chạy khi máy chủ thử nghiệm đang trống. Cả hai nhận URL WebSocket thay thế qua đối số đầu tiên. `node account-smoke.js` kiểm tra đăng ký và phòng có khóa với 30 người trên Worker cục bộ ở cổng 8787. Khi chạy thử từ Godot editor, đặt biến môi trường RED_MESA_LOCAL=1 để dùng máy chủ này.

Để kiểm tra bot từ đầu đến cuối, chạy Worker cục bộ trên cổng 8787 với hàng chờ trống rồi chạy `godot --headless --path . --script tests/bot_match.gd` ở gốc dự án. Bài thử dùng kết nối khách cục bộ, mất khoảng hai phút. Dùng `godot --headless --path . --script tests/room_hud.gd` để kiểm tra minimap và các mốc thu bo.

## Phát hành bản cập nhật

Máy chủ tệp `red-mesa-updates` hoạt động độc lập với Worker trận đấu. Nó chỉ phục vụ danh sách phiên bản đã ký và gói PCK theo mã SHA-256. Tệp `update_key.pem` là khóa công khai được đóng gói trong bản Windows. Khóa ký tại `%LOCALAPPDATA%\RedMesaPublisher\release.dpapi` được Windows bảo vệ theo tài khoản phát hành. Giữ nguyên khóa và hồ sơ Windows này. Không đưa khóa riêng vào Git, gói game hay thư mục tải lên. Mất khóa sẽ cần phân phối lại bản Windows có khóa công khai mới.

1. Dùng cùng tài khoản Windows và Godot 4.7.2. Tăng số nguyên trong **release.txt** cho từng lần phát hành. Ví dụ 20501 tương ứng 2.5.1. Cập nhật tiêu đề README và hai trường phiên bản Windows trong **export_presets.cfg** thành phiên bản tương ứng (2.5.1.0). Chạy `npm.cmd test` trong **server/** để kiểm tra trước khi đóng gói.
2. Từ thư mục dự án, chạy `.\tools\release.ps1 -Godot godot` để tạo và ký gói cục bộ. Có thể thay `godot` bằng đường dẫn đầy đủ đến Godot console. Kiểm tra gói trước khi đưa lên mạng.
3. Để phát hành chính gói đã kiểm tra, trong **server/** chạy `.\node_modules\.bin\wrangler.cmd deploy --config updates.toml`. Hoặc chạy `.\tools\release.ps1 -Godot godot -Deploy` ở thư mục dự án để tạo và phát hành trong một lần. Kiểm tra [phiên bản đang phát hành](https://red-mesa-updates.thanhdoi-it96.workers.dev/latest.json). Không dùng lại số phiên bản cũ khi sửa lỗi.
4. Trong **server/**, chạy `npm.cmd run deploy` để cập nhật Worker trận đấu từ cùng mã nguồn. Chạy `npm.cmd run check:live` để đối chiếu phiên bản với `/health` và bản cập nhật đã ký. Lệnh `release.ps1 -Deploy` ở bước 3 chỉ phát hành gói cập nhật.
5. Xuất lại bản Windows mới nhất cho người mới và chép **README.md** thành **Huong-dan.txt** trong thư mục game trước khi nén ZIP. Người đang dùng bản hỗ trợ cập nhật chỉ cần vào màn hình chính.

Gói tải về tối đa 24 MiB, bao gồm cảnh, mã game và tài nguyên. Cơ chế này giữ nguyên Godot, khóa xác minh, trình nạp ban đầu trong updates.gd và cấu hình khởi động trong tệp EXE. Đổi các phần đó hoặc thay đổi định dạng gói cần một bản Windows nền mới.

## Mở mã nguồn

Dùng Godot 4.7.2, chọn Import rồi mở **project.godot**. Nhấn F6 hoặc F5 trong trình biên tập để chạy cảnh chính. Mã chia theo điều khiển trong game.gd, hoạt ảnh trong guard.gd, hòm thả dù trong airdrop.gd, trang bị trong equipment.gd, thông số súng trong weapons.gd, chiến đấu trong combat.gd, bản đồ trong valley.gd, vòng bo trong zone.gd, sân tập trong desert.gd và giao diện trong hud.gd.

Tệp Guard.glb đã có khung xương và có thể nhập trực tiếp vào Godot. Các chuyển động được tính trong guard.gd khi game chạy. Để tạo lại Guard.glb từ tệp gốc low_poly_security_guard.glb, chạy `node tools/rig-guard.cjs`.

[Danh sách đã chọn](asset_library/red_mesa_selection.json) và [nguồn model](asset_library/SOURCES.md) nằm trong thư viện gốc. Thư mục này được bỏ qua khi xuất game. Chạy `godot --headless --script tools/bake_field_models.gd` để tạo lại mesh tĩnh trong **field_models/** từ 63 mẫu đã lọc, theo bảng ghép trong **field_kit.gd**. Để tạo ảnh trong **thumbs/**, chạy `godot --path . --script tools/thumbnails.gd` với trình kết xuất đồ họa rồi chạy lệnh nhập tài nguyên bên dưới.

Lệnh kiểm tra từ thư mục dự án khi Godot có trong PATH

```powershell
godot --headless --path . --import
godot --headless --path . --fixed-fps 60 --quit-after 2200 -- --verify
godot --headless --path . --fixed-fps 60 --quit-after 2200 -- --verify --loadout
godot --path . --fixed-fps 60 --quit-after 2200 -- --verify --models
godot --headless --path . --fixed-fps 60 --quit-after 2200 -- --verify --loot
godot --path . --fixed-fps 60 --quit-after 2200 -- --verify --range
godot --path . --fixed-fps 60 --quit-after 2200 -- --verify --valley
godot --headless --path . --export-release Windows build/DogG/DogG.exe
```

Preset Windows dùng mẫu xuất cục bộ trong .tools/windows_release_x86_64.exe. Khi chuyển mã nguồn sang máy khác, có thể cài export templates đúng phiên bản và để trống Custom Template Release trong preset Windows.

## Ghi công

- [Low poly security guard](https://sketchfab.com/3d-models/low-poly-security-guard-abaf0f47b2c4413986919bb5c673face) của Jose Manuel theo [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Đã đổi hệ trục, điều chỉnh kích thước, bỏ súng gắn cố định, thêm khung xương và chuyển động. Giữ ghi công này khi chia sẻ.
- [Godot Engine](https://godotengine.org/license/) theo giấy phép MIT. Thông tin các thư viện đi kèm có tại [Godot COPYRIGHT](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt).
