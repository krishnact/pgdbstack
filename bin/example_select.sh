export TOKEN="$1"

curl  https://dbstack1.axcallai.com:6080/db/sample07/books -X POST \
     -H "Authorization: Bearer $TOKEN"   
